terraform {
  backend "s3" {
    bucket       = "tfstate-<DEV_ACCOUNT_ID>-eu-west-2" # landing zone output: state_buckets.dev
    key          = "link-shortener/dev.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
