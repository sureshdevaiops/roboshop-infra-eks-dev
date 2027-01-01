module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.31.0"

  name = local.common_name # roboshop-dev
  kubernetes_version = var.eks_version

  subnet_ids = local.private_subnet_ids

  # Module default is private endpoint only, so kubectl works only from bastion

  # SGs are created in 10-sg, rules are in 20-sg-rules
  create_security_group = false
  security_group_id = local.eks_control_plane_sg_id
  create_node_security_group = false
  node_security_group_id = local.eks_node_sg_id

  # No customer KMS key
  create_kms_key = false
  encryption_config = null

  # Bastion role is the cluster admin.
  # Don't set enable_cluster_creator_admin_permissions, it duplicates this entry when we apply from bastion
  access_entries = {
    bastion = {
      principal_arn = data.aws_iam_role.bastion.arn
      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }

  # most_recent = false gives the default addon version of the control plane version
  addons = {
    vpc-cni = {
      before_compute = true # nodes need networking to become Ready
      most_recent = false
    }
    eks-pod-identity-agent = {
      before_compute = true
      most_recent = false
    }
    kube-proxy = {
      most_recent = false
    }
    coredns = {
      most_recent = false
    }
  }

  # blue and green are identical except colour and version
  eks_managed_node_groups = {
    blue = {
      create = var.enable_blue
      name = "${local.common_name}-blue" # roboshop-dev-blue
      use_name_prefix = false # exact name, no random suffix

      kubernetes_version = var.blue_version
      # default is true, it replaces nodes on any apply after AWS releases a new AMI
      use_latest_ami_release_version = false

      instance_types = var.node_instance_types
      capacity_type = var.node_capacity_type
      min_size = var.node_min_size
      max_size = var.node_max_size
      desired_size = var.node_desired_size

      # used for cordon and drain
      labels = {
        nodegroup = "blue"
      }
    }

    green = {
      create = var.enable_green
      name = "${local.common_name}-green" # roboshop-dev-green
      use_name_prefix = false # exact name, no random suffix

      kubernetes_version = var.green_version
      # default is true, it replaces nodes on any apply after AWS releases a new AMI
      use_latest_ami_release_version = false

      instance_types = var.node_instance_types
      capacity_type = var.node_capacity_type
      min_size = var.node_min_size
      max_size = var.node_max_size
      desired_size = var.node_desired_size

      # used for cordon and drain
      labels = {
        nodegroup = "green"
      }
    }
  }

  tags = local.common_tags
}
