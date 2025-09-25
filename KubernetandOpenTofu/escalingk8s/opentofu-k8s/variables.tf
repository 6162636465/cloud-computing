variable "frontend_image" {
  type = string
}

variable "ingress_host" {
  type    = string
  default = "todo.local"
}

variable "min_replicas" {
  type    = number
  default = 1
}

variable "max_replicas" {
  type    = number
  default = 6
}

variable "cpu_target_utilization" {
  type    = number
  default = 60
}
