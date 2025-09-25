# cloud-computing
laboratorios de cloud
## laboratorio1: Contenedores 
Crear una aplicación (tema libre) que se componga de 3 contenedores: frontend, backend y base de datos.
Subir un archivo en el que se explique como realizó la configuración de sus contenedores, como interactuan,  entre otros aspectos importantes, así como en enlace a los enlaces al repositorio - [Ir a Contenedores](Contenedores/README.md) .

![esplicacion imagen](Imagenes/InformacionGeneral.png)

## laboratorio2: Autoscaling 
Este laboratorio despliega una app To-Do separada en frontend, backend y base de datos, usando Docker en el Steam Deck (Windows) y K3s (Kubernetes ligero) en una Raspberry Pi 4 (Kali). OpenTofu se usa como IaaC para declarar y aplicar los manifiestos de Kubernetes (Namespace, Deployment, Service, Ingress y HPA). La arquitectura actual deja backend+DB en Docker (Deck) y frontend en K3s (Pi) con autoscaling por CPU. - [Ir a KubernetandOpenTofu](KubernetandOpenTofu/README.md) .

![esplicacion imagen](Imagenes/Arquitectura2V1.png)
