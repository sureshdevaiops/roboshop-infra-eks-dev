variable "project" {
    default = "roboshop"
}

variable "environment" {
    default = "dev"
}

# When you change this, update iam-policy.json also
variable "controller_version" {
    default = "3.8.0"
}
