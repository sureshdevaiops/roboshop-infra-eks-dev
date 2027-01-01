variable "project" {
    default = "roboshop"
}

variable "environment" {
    default = "dev"
}

/* variable "mongodb_sg_name" {
    default = "mongodb"
}

variable "redis_sg_name" {
    default = "redis"
} */

variable "sg_names" {
    default = [
        "mongodb", "redis", "mysql", "rabbitmq",
        "catalogue", "user", "cart", "shipping", "payment",
        "backend_alb",
        "frontend",
        "frontend_alb",
        "bastion", "vpn",
        "eks_control_plane", "eks_node" # always add new SGs at the end, count recreates existing SGs if we add in the middle
    ]
}



