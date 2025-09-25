resource "kubernetes_namespace" "todo" {
  metadata {
    name = "todo"
  }
}

resource "kubernetes_deployment" "frontend" {
  metadata {
    name      = "todo-frontend"
    namespace = kubernetes_namespace.todo.metadata[0].name
    labels    = { app = "todo-frontend" }
  }

  spec {
    replicas = 1
    selector {
      match_labels = { app = "todo-frontend" }
    }

    template {
      metadata {
        labels = { app = "todo-frontend" }
      }
      spec {
        container {
          name  = "frontend"
          image = var.frontend_image

          port {
            container_port = 80
          }

          image_pull_policy = "Always"

          resources {
            requests = { cpu = "100m", memory = "128Mi" }
            limits   = { cpu = "500m", memory = "256Mi" }
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 80
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }

          liveness_probe {
            http_get {
              path = "/"
              port = 80
            }
            initial_delay_seconds = 10
            period_seconds        = 10
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "frontend" {
  metadata {
    name      = "todo-frontend-svc"
    namespace = kubernetes_namespace.todo.metadata[0].name
    labels    = { app = "todo-frontend" }
  }

  spec {
    selector = { app = "todo-frontend" }

    port {
      name        = "http"
      port        = 80
      target_port = 80
    }

    type = "ClusterIP"
  }
}

resource "kubernetes_ingress_v1" "frontend" {
  metadata {
    name      = "todo-frontend-ing"
    namespace = kubernetes_namespace.todo.metadata[0].name
  }

  spec {
    rule {
      host = var.ingress_host
      http {
        path {
          path      = "/"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.frontend.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_horizontal_pod_autoscaler_v2" "frontend" {
  metadata {
    name      = "todo-frontend-hpa"
    namespace = kubernetes_namespace.todo.metadata[0].name
  }

  spec {
    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = kubernetes_deployment.frontend.metadata[0].name
    }

    min_replicas = var.min_replicas
    max_replicas = var.max_replicas

    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = var.cpu_target_utilization
        }
      }
    }
  }
}
