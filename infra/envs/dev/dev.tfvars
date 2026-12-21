environment         = "dev"
vpc_cidr            = "10.20.0.0/16"
desired_count       = 1
db_instance_class   = "db.t4g.micro"
deletion_protection = false

# Week 9 (aws-landing-zone network outputs). Leave empty to keep this VPC's own NAT.
transit_gateway_id   = ""
flow_logs_bucket_arn = ""
