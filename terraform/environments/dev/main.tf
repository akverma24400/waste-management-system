
# ------------------------------------------
# 1. DATA SOURCES
# ------------------------------------------

data "aws_availability_zones" "available" {
  state = "available"
}

# ------------------------------------------
# 2. LOCAL CONFIGURATION
# ------------------------------------------

locals {
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    2
  )
}

# ------------------------------------------
# 3. VPC
# ------------------------------------------

resource "aws_vpc" "ecotrack_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "ecotrack-vpc"
  }
}

# ------------------------------------------
# 4. INTERNET GATEWAY
# ------------------------------------------

resource "aws_internet_gateway" "ecotrack_igw" {
  vpc_id = aws_vpc.ecotrack_vpc.id

  tags = {
    Name = "ecotrack-igw"
  }
}

# ------------------------------------------
# 5. PUBLIC SUBNETS
# ------------------------------------------

resource "aws_subnet" "public" {
  for_each = {
    for index, az in local.availability_zones :
    tostring(index) => az
  }

  vpc_id                  = aws_vpc.ecotrack_vpc.id
  availability_zone       = each.value
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, tonumber(each.key))
  map_public_ip_on_launch = true

  tags = {
    Name = "ecotrack-public-subnet-${each.key}"

    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    "kubernetes.io/role/elb"                    = "1"
  }
}

# ------------------------------------------
# 6. PUBLIC ROUTE TABLE
# ------------------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.ecotrack_vpc.id

  tags = {
    Name = "ecotrack-public-route-table"
  }
}

resource "aws_route" "internet_route" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.ecotrack_igw.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ------------------------------------------
# 7. EKS CLUSTER IAM ROLE
# ------------------------------------------

resource "aws_iam_role" "eks_cluster_role" {
  name = "${var.cluster_name}-cluster-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "eks.amazonaws.com"
      }

      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  role = aws_iam_role.eks_cluster_role.name

  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

# ------------------------------------------
# 8. EKS CLUSTER
# ------------------------------------------

resource "aws_eks_cluster" "ecotrack" {
  name     = var.cluster_name
  role_arn = aws_iam_role.eks_cluster_role.arn
  version  = var.kubernetes_version

  vpc_config {
    subnet_ids = [
      for subnet in aws_subnet.public : subnet.id
    ]

    endpoint_private_access = false
    endpoint_public_access  = true

    public_access_cidrs = var.cluster_endpoint_public_access_cidrs
  }

  access_config {
    authentication_mode = "API_AND_CONFIG_MAP"

    bootstrap_cluster_creator_admin_permissions = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster_policy
  ]

  tags = {
    Name = var.cluster_name
  }
}

# ------------------------------------------
# 9. WORKER NODE IAM ROLE
# ------------------------------------------

resource "aws_iam_role" "eks_node_role" {
  name = "${var.cluster_name}-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "ec2.amazonaws.com"
      }

      Action = "sts:AssumeRole"
    }]
  })
}

# Worker node permissions

resource "aws_iam_role_policy_attachment" "worker_node_policy" {
  role = aws_iam_role.eks_node_role.name

  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "worker_cni_policy" {
  role = aws_iam_role.eks_node_role.name

  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "worker_ecr_policy" {
  role = aws_iam_role.eks_node_role.name

  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

# ------------------------------------------
# 10. EKS MANAGED NODE GROUP
# ------------------------------------------

resource "aws_eks_node_group" "ecotrack_nodes" {
  cluster_name    = aws_eks_cluster.ecotrack.name
  node_group_name = "${var.cluster_name}-workers"
  node_role_arn   = aws_iam_role.eks_node_role.arn

  subnet_ids = [
    for subnet in aws_subnet.public : subnet.id
  ]

  instance_types = [var.instance_type]
  capacity_type  = "ON_DEMAND"

  scaling_config {
    desired_size = var.desired_nodes
    min_size     = var.min_nodes
    max_size     = var.max_nodes
  }

  depends_on = [
    aws_iam_role_policy_attachment.worker_node_policy,
    aws_iam_role_policy_attachment.worker_cni_policy,
    aws_iam_role_policy_attachment.worker_ecr_policy
  ]

  tags = {
    Name = "${var.cluster_name}-workers"
  }
}

# ------------------------------------------
# 11. EKS ADD-ONS
# ------------------------------------------

resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.ecotrack.name
  addon_name   = "vpc-cni"

  depends_on = [
    aws_eks_node_group.ecotrack_nodes
  ]
}

resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.ecotrack.name
  addon_name   = "coredns"

  depends_on = [
    aws_eks_node_group.ecotrack_nodes
  ]
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.ecotrack.name
  addon_name   = "kube-proxy"

  depends_on = [
    aws_eks_node_group.ecotrack_nodes
  ]
}
