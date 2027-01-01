locals {
    common_name = "${var.project}-${var.environment}" # roboshop-dev
    service_account = "aws-load-balancer-controller"
    oidc_provider_arn = data.aws_iam_openid_connect_provider.main.arn
    oidc_issuer = replace(data.aws_eks_cluster.main.identity[0].oidc[0].issuer, "https://", "")
    vpc_id = data.aws_eks_cluster.main.vpc_config[0].vpc_id
    common_tags = {
        Project = var.project
        Environment = var.environment
        Terraform = "true"
        Name = "${var.project}-${var.environment}-aws-lb-controller"
    }
}
