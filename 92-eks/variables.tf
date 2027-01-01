variable "project" {
    default = "roboshop"
}

variable "environment" {
    default = "dev"
}

# Control plane version
variable "eks_version" {
    default = "1.36"
}

# Each colour has its own version, so control plane upgrade does not touch the nodes
variable "enable_blue" {
    #default = false
    default = true
}

variable "blue_version" {
    default = "1.36"
}

variable "enable_green" {
    #default = true
    default = false
}

variable "green_version" {
    default = "1.36"
}

variable "node_instance_types" {
    default = ["t3.large", "t3a.large", "m5.large", "m6i.large"] # more types, more chances of getting SPOT
}

variable "node_capacity_type" {
    default = "SPOT"
}

variable "node_min_size" {
    default = 2
}

variable "node_max_size" {
    default = 5
}

variable "node_desired_size" {
    default = 2
}
