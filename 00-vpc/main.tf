module "vpc" {
    #source = "../../terraform-aws-vpc"
    source = "git::https://github.com/daws-92s/terraform-aws-vpc.git?ref=main"
    project = var.project
    environment = var.environment

    # AWS Load Balancer Controller finds the subnets using these tags
    public_subnet_tags = {
        "kubernetes.io/role/elb" = "1" # internet facing load balancers
    }
    private_subnet_tags = {
        "kubernetes.io/role/internal-elb" = "1" # internal load balancers
    }
}