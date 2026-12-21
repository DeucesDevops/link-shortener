terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-west-2"
  default_tags {
    tags = {
      Project     = "link-shortener"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

variable "environment" { type = string }
variable "image_tag" {
  description = "Git commit SHA of the image to run. Set by the deploy workflow."
  type        = string
}
variable "ecr_registry" {
  description = "<shared-account-id>.dkr.ecr.eu-west-2.amazonaws.com"
  type        = string
}
variable "vpc_cidr" { type = string }
variable "desired_count" { type = number }
variable "db_instance_class" { type = string }
variable "deletion_protection" { type = bool }
variable "certificate_arn" {
  type    = string
  default = ""
}
variable "base_url" {
  description = "Public URL of the app. Empty means the load balancer address."
  type        = string
  default     = ""
}
variable "alert_email" {
  type    = string
  default = ""
}
variable "slack_team_id" {
  type    = string
  default = ""
}
variable "slack_channel_id" {
  type    = string
  default = ""
}
variable "transit_gateway_id" {
  description = "Week 9: aws-landing-zone network output. Empty = this VPC keeps its own NAT."
  type        = string
  default     = ""
}
variable "flow_logs_bucket_arn" {
  type    = string
  default = ""
}

locals {
  name = "link-shortener-${var.environment}"
}

module "network" {
  source               = "../../modules/network"
  name                 = local.name
  cidr                 = var.vpc_cidr
  transit_gateway_id   = var.transit_gateway_id
  flow_logs_bucket_arn = var.flow_logs_bucket_arn
}

module "alb" {
  source          = "../../modules/alb"
  name            = local.name
  vpc_id          = module.network.vpc_id
  subnet_ids      = module.network.public_subnet_ids
  certificate_arn = var.certificate_arn
}

module "rds" {
  source                     = "../../modules/rds"
  name                       = local.name
  vpc_id                     = module.network.vpc_id
  subnet_ids                 = module.network.private_subnet_ids
  allowed_security_group_ids = [module.app.security_group_id]
  instance_class             = var.db_instance_class
  deletion_protection        = var.deletion_protection
}

module "app" {
  source                = "../../modules/ecs-service"
  name                  = local.name
  vpc_id                = module.network.vpc_id
  subnet_ids            = module.network.private_subnet_ids
  alb_security_group_id = module.alb.security_group_id
  target_group_arn      = module.alb.target_group_arn
  image                 = "${var.ecr_registry}/link-shortener:${var.image_tag}"
  db_host               = module.rds.endpoint
  db_name               = module.rds.db_name
  db_secret_arn         = module.rds.master_secret_arn
  base_url              = var.base_url != "" ? var.base_url : "http://${module.alb.dns_name}"
  desired_count         = var.desired_count
}

module "monitoring" {
  source                  = "../../modules/monitoring"
  name                    = local.name
  alb_arn_suffix          = module.alb.arn_suffix
  target_group_arn_suffix = module.alb.target_group_arn_suffix
  cluster_name            = module.app.cluster_name
  service_name            = module.app.service_name
  db_identifier           = module.rds.identifier
  log_group_name          = module.app.log_group_name
  alert_email             = var.alert_email
  slack_team_id           = var.slack_team_id
  slack_channel_id        = var.slack_channel_id
}

output "transit_gateway_attachment_id" {
  value = module.network.transit_gateway_attachment_id
}

output "url" {
  value = var.base_url != "" ? var.base_url : "http://${module.alb.dns_name}"
}
