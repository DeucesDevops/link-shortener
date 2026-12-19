# Week 4: bring the hand-built ("ClickOps") setup under Terraform.
#
# 1. Fill in the IDs from the console (VPC > Your VPCs, EC2 > Instances, ...).
# 2. terraform init
# 3. terraform plan -generate-config-out=generated.tf
# 4. Tidy generated.tf (remove read-only and default values), then repeat
#    terraform plan until it says "No changes".
# 5. Delete this file's import blocks once the import is applied: they only run once.

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket       = "tfstate-<DEV_ACCOUNT_ID>-eu-west-2"
    key          = "link-shortener/imported.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-west-2"
}

import {
  to = aws_vpc.clickops
  id = "vpc-REPLACE_ME"
}

import {
  to = aws_subnet.clickops_public
  id = "subnet-REPLACE_ME"
}

import {
  to = aws_internet_gateway.clickops
  id = "igw-REPLACE_ME"
}

import {
  to = aws_route_table.clickops_public
  id = "rtb-REPLACE_ME"
}

import {
  to = aws_security_group.clickops_web
  id = "sg-REPLACE_ME"
}

import {
  to = aws_instance.clickops_server
  id = "i-REPLACE_ME"
}
