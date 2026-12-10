# ==============================================================================
# Network: devops-vpc 10.0.0.0/24 (rubric "Rangkaian VPC")
# ==============================================================================
# Public subnet 10.0.0.0/25 (web) and private subnet 10.0.0.128/25 (controller,
# monitoring) in one AZ. devops-igw, devops-ngw, devops-public-route and
# devops-private-route are named exactly as the rubric table.
# Module: terraform-aws-modules/vpc (lessons ansible1/prometheus/grafana); the
# module also creates the NAT gateway, its EIP and the private route.
# ==============================================================================

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.7"

  name = "devops-vpc"
  cidr = "10.0.0.0/24"
  azs  = ["ap-southeast-1a"]

  public_subnets       = ["10.0.0.0/25"]
  public_subnet_names  = ["devops-public-subnet"]
  private_subnets      = ["10.0.0.128/25"]
  private_subnet_names = ["devops-private-subnet"]

  enable_nat_gateway      = true
  single_nat_gateway      = true
  nat_gateway_tags        = { Name = "devops-ngw" }
  nat_eip_tags            = { Name = "devops-ngw-eip" }
  map_public_ip_on_launch = false
  enable_dns_hostnames    = true
  enable_dns_support      = true

  igw_tags                 = { Name = "devops-igw" }
  public_route_table_tags  = { Name = "devops-public-route" }
  private_route_table_tags = { Name = "devops-private-route" }
}
