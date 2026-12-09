module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.7"

  name = "devops-vpc"
  cidr = "10.0.0.0/24"
  azs  = [var.availability_zone]

  public_subnets       = ["10.0.0.0/25"]
  public_subnet_names  = ["devops-public-subnet"]
  private_subnets      = ["10.0.0.128/25"]
  private_subnet_names = ["devops-private-subnet"]

  # NAT is created below so we can pin its private IP and name it exactly "devops-ngw"
  enable_nat_gateway      = false
  map_public_ip_on_launch = false
  enable_dns_hostnames    = true
  enable_dns_support      = true

  igw_tags                 = { Name = "devops-igw" }
  public_route_table_tags  = { Name = "devops-public-route" }
  private_route_table_tags = { Name = "devops-private-route" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "devops-ngw-eip" }
}

resource "aws_nat_gateway" "ngw" {
  allocation_id = aws_eip.nat.id
  subnet_id     = module.vpc.public_subnets[0]
  private_ip    = local.nat_ip
  tags          = { Name = "devops-ngw" }

  depends_on = [module.vpc]
}

resource "aws_route" "private_nat" {
  route_table_id         = module.vpc.private_route_table_ids[0]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.ngw.id
}
