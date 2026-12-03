# Production: the module on your own domain, invitations by mail, no public
# sign-in and no reset. Pin the module to a release; a newer
# release is a change of version.
terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-central-1"
}

# CloudFront and its certificate live in us-east-1.
provider "aws" {
  alias  = "global"
  region = "us-east-1"
}

module "wiki" {
  source  = "Tozapid/wiki-serverless/aws"
  version = "1.8.2"

  providers = {
    aws        = aws
    aws.global = aws.global
  }

  name              = "wiki"
  domain_name       = "wiki.example.com"
  route53_zone_name = "example.com"
  # Cognito mails it a temporary password; it invites the others.
  admin_email = "you@example.com"
}

output "site_url" {
  description = "Address of the wiki."
  value       = module.wiki.site_url
}
