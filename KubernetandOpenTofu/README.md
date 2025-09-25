# Autoscaling en LAN con Docker, K3s y OpenTofu
## 1.- Arquitectura

![explicacion imagen](../Imagenes/Arquitectura2V1.png)

- **V1 (actual)**
  - Steam Deck (Windows + Docker/Compose): (backend (FastAPI/uvicorn) expuesto en :8000 - postgres en red interna de Docker
  - Raspberry Pi 4 (Kali + K3s) : frontend (Nginx estático) desplegado vía OpenTofu → K3s - Traefik (Ingress) y metrics-server vienen con K3s - HPA escala el Deployment/todo-frontend por CPU
  - Registry (Docker Hub): Imagen multi-arch javieros157/todo-frontend:v1 (amd64/arm64)

![explicacion imagen](../Imagenes/Arquitectura2V2.png)

- **V2 (trabajos futuros)**
  - Agregar un worker adicional o migrar backend también a K3s.
  - Introducir KEDA para escalado por eventos/RPS.
  - Proxy /api en Traefik para evitar recompilar el frontend cuando cambie la IP del Deck.
  - TLS local (Traefik) y observabilidad (Prometheus/Grafana).

## 2.- (Raspberry)Kali Linux instalar open tofu

![explicacion imagen](../Imagenes/InstalacionOpentofu.png)
No pude instalar OpenTofu con el repo .deb (errores de llaves/firmas o paquetes no disponibles para mi distro).
Causa probable: incompatibilidad puntual del repositorio binario con Kali y/o artefactos precompilados; además la Pi es ARM64, así que opté por compilar desde fuente.

```bash
# 1) Prerrequisitos
sudo apt update
sudo apt install -y git build-essential golang-go make ca-certificates
# Verifica Go (1.21+ recomendado)
go version
# 2) Clonar y compilar
git clone https://github.com/opentofu/opentofu.git
cd opentofu
# Compilación estándar (detecta linux/arm64 automáticamente)
make build
# El binario queda en ./bin/tofu (o ./build/ según versión de makefile)
ls -l bin/tofu || ls -l build/tofu
# 3) Instalar el binario en el PATH del sistema
sudo install -m 0755 bin/tofu /usr/bin/tofu 2>/dev/null || \
sudo install -m 0755 build/tofu /usr/bin/tofu
# 4) Probar
tofu version
```
## 3.- (Steam Deck)Backend + DB (Deck / Docker)
1.- verificar los puertos de la deck  en C:\Windows\System32\drivers\etc\hosts
2.- Arranca tu docker-compose con backend en :8000 y Postgres en red interna.
3.- Verifica:
```bash
curl.exe http://localhost:8000/health
```
## 4.- Frontend (build multi-arch y despliegue con OpenTofu → K3s)

### 1.-Inicializar

![explicacion imagen](../Imagenes/OpenTofuini.png)

```bash
tofu init
```
### 2.-Plan

![explicacion imagen](../Imagenes/TofuPlan.png)

```bash
tofu plan
```
### 3.-Aplicar cambios

![explicacion imagen](../Imagenes/Getpods.png)

```bash
tofu apply -auto-approve
kubectl -n todo get pods,svc,ing,hpa -o wide
```
### 4.-Actualizar versión del frontend
antes de subir un cambio verificar actividad

![explicacion imagen](../Imagenes/VerificacionActualizacion.png)

```bash
docker buildx build \
  --platform linux/arm64,linux/amd64 \
  --build-arg VITE_API_URL="http://<IP_DEL_DECK>:8000" \
  -t javieros157/todo-frontend:v2 \
  --push .
```

### 5.- Probar autoscaling (generador de carga multi-arch)

![explicacion imagen](../Imagenes/TofuAutoApprove.png)

```bash
kubectl -n todo create deployment loadgen --image=curlimages/curl -- /bin/sh -c '
while true; do
  for i in $(seq 1 200); do
    curl -s http://todo-frontend-svc.todo.svc.cluster.local/ > /dev/null &
  done
  wait
done'
kubectl -n todo scale deployment/loadgen --replicas=8
watch -n 2 'kubectl -n todo get hpa,pods'
# limpiar:
kubectl -n todo delete deployment loadgen
```
## 5.- Archivos de configuracion Opentofu


### Archivos de OpenTofu en la Raspberry (IaC de Kubernetes)
```bash
~/Desktop/escalingk8s/
├─ frontend/                       # Dockerfile + fuente del frontend
└─ opentofu-k8s/                   # IaC (OpenTofu) que aplica en K3s
   ├─ providers.tf
   ├─ variables.tf
   ├─ main.tf
   ├─ terraform.tfvars
   ├─ .terraform.lock.hcl
   ├─ terraform.tfstate            # (estado local) 
   └─ terraform.tfstate.backup     # (backup estado) 
```
### Enlace con K3s (kubeconfig)
Antes de usar tofu/kubectl, asegúrate de que tu usuario puede leer el kubeconfig de K3s:
```bash
# en la Raspberry
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $USER:$USER ~/.kube/config
export KUBECONFIG=~/.kube/config       
```
### ¿Qué hace cada archivo?
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/providers.tf) 
Declara el provider de Kubernetes (hashicorp/kubernetes) y le dice a OpenTofu qué kubeconfig usar (K3s).
Es el puente OpenTofu → API de K8s.
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/variables.tf)
Define inputs parametrizables del despliegue.
Aquí ajustas defaults como el host del Ingress o el target de CPU del HPA.
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/terraform.tfvars) 
Valores concretos para tus variables (tu imagen/tag real, host, etc.).
Modifica solo este archivo cuando cambies de versión/tag o quieras bajar/subir el objetivo de CPU.
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/main.tf) 
Declara los recursos de Kubernetes que componen el frontend Este archivo es la fuente de verdad del despliegue del frontend en K3s.
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/.terraform.lock.hcl) 
Bloquea versiones de proveedores para builds reproducibles.Sí se puede versionar (recomendado) para que todos usen las mismas versiones del provider
[Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/terraform.tfstate)  y [Ir a KubernetandOpenTofu](escalingk8s/opentofu-k8s/terraform.tfstate.backup) 
Contienen el estado actual aplicado (qué recursos existen y sus metadatos).No deben versionarse (pueden tener datos sensibles y cambian en cada apply).

