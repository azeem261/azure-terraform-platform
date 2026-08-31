# Standalone example: one Linux VM

Proves the modules work on their own, with no foundation stack and no environment
scaffolding. Copy this directory anywhere, set `subscription_id`, and apply.

```bash
terraform init
terraform apply -var subscription_id=<your-sub-id>
```

State is local here, which is fine for a scratch test and wrong for anything else.

What it creates: a resource group, a VNet with one subnet, and a Linux VM with no
public IP. Terraform generates an SSH key pair; the private key is a sensitive output:

```bash
terraform output -raw ssh_private_key_pem > vm_key.pem
chmod 600 vm_key.pem
```

There is no public IP by design, so reach it through Bastion or a peered network. To
add Bastion, add a `/26` subnet named `AzureBastionSubnet` and call
`modules/bastion`.

Tear down with `terraform destroy`.
