# Tests for the naming module.
#
# This module creates no resources, so it runs entirely offline with `command = plan`
# and needs no Azure credentials. That makes it the one place in the repo where real
# unit tests are cheap -- and it is worth testing, because every resource name in every
# environment comes from here, so a regression is estate-wide.
#
# Run: terraform -chdir=modules/naming test

variables {
  workload    = "payments"
  environment = "dev"
  location    = "westeurope"
}

run "region_short_code_is_derived" {
  command = plan

  assert {
    condition     = output.region_short == "weu"
    error_message = "westeurope should map to weu, got ${output.region_short}"
  }
}

run "location_is_normalised" {
  command = plan

  variables {
    location = "West Europe"
  }

  assert {
    condition     = output.location == "westeurope"
    error_message = "Location should be lowercased with spaces removed, got ${output.location}"
  }

  assert {
    condition     = output.region_short == "weu"
    error_message = "A display-form region name should still resolve its short code"
  }
}

run "unknown_region_falls_back_rather_than_failing" {
  command = plan

  variables {
    location = "marsnorth"
  }

  assert {
    # Truncates to 4 chars rather than erroring, so a brand-new Azure region never
    # blocks a deploy while waiting for the lookup table to be updated.
    condition     = output.region_short == "mars"
    error_message = "An unmapped region should fall back to a 4-char prefix, got ${output.region_short}"
  }
}

run "region_override_wins" {
  command = plan

  variables {
    region_short_override = "xyz"
  }

  assert {
    condition     = output.region_short == "xyz"
    error_message = "region_short_override should take precedence over the lookup table"
  }
}

run "dashed_names_follow_the_convention" {
  command = plan

  assert {
    condition     = output.names["resource_group"] == "rg-payments-dev-weu-001"
    error_message = "Got ${output.names["resource_group"]}"
  }

  assert {
    condition     = output.names["kubernetes_cluster"] == "aks-payments-dev-weu-001"
    error_message = "Got ${output.names["kubernetes_cluster"]}"
  }
}

run "storage_account_name_obeys_azure_rules" {
  command = plan

  assert {
    # Lowercase alphanumeric only, 3-24 chars. Azure rejects anything else.
    condition     = can(regex("^[a-z0-9]{3,24}$", output.names["storage_account"]))
    error_message = "Storage name '${output.names["storage_account"]}' breaks Azure naming rules"
  }

  assert {
    condition     = output.names["storage_account"] == "stpaymentsdevweu001"
    error_message = "Got ${output.names["storage_account"]}"
  }
}

run "container_registry_name_obeys_azure_rules" {
  command = plan

  assert {
    # Alphanumeric only, 5-50 chars.
    condition     = can(regex("^[a-zA-Z0-9]{5,50}$", output.names["container_registry"]))
    error_message = "Registry name '${output.names["container_registry"]}' breaks Azure naming rules"
  }
}

run "key_vault_name_is_capped_at_24_chars" {
  command = plan

  variables {
    # 12 chars is the module's maximum. kv- + 12 + -dev + -weu + -001 is 27 chars,
    # so this is the worst case the truncation has to handle.
    workload = "verylongwork"
  }

  assert {
    # Azure hard-caps Key Vault names at 24 characters. A long workload name must be
    # truncated here rather than failing at apply.
    condition     = length(output.names["key_vault"]) <= 24
    error_message = "Key Vault name '${output.names["key_vault"]}' is ${length(output.names["key_vault"])} chars, over the Azure limit of 24"
  }
}

run "instance_can_be_omitted" {
  command = plan

  variables {
    instance = ""
  }

  assert {
    condition     = output.names["resource_group"] == "rg-payments-dev-weu"
    error_message = "An empty instance should be dropped from names, got ${output.names["resource_group"]}"
  }
}

run "tags_include_the_standard_set" {
  command = plan

  variables {
    owner       = "platform-team"
    cost_center = "CC-1234"
  }

  assert {
    condition     = output.tags["workload"] == "payments"
    error_message = "workload tag missing or wrong"
  }

  assert {
    condition     = output.tags["managedBy"] == "terraform"
    error_message = "managedBy tag should mark these resources as Terraform-managed"
  }

  assert {
    condition     = output.tags["owner"] == "platform-team"
    error_message = "owner tag should be emitted when supplied"
  }

  assert {
    condition     = output.tags["costCenter"] == "CC-1234"
    error_message = "costCenter tag should be emitted when supplied"
  }
}

run "optional_tags_are_omitted_when_null" {
  command = plan

  assert {
    condition     = !contains(keys(output.tags), "owner")
    error_message = "owner should be absent, not empty, when not supplied"
  }

  assert {
    condition     = !contains(keys(output.tags), "costCenter")
    error_message = "costCenter should be absent, not empty, when not supplied"
  }
}

run "extra_tags_override_generated_ones" {
  command = plan

  variables {
    extra_tags = {
      criticality = "mission-critical"
      customTag   = "value"
    }
  }

  assert {
    condition     = output.tags["criticality"] == "mission-critical"
    error_message = "extra_tags should win over generated defaults"
  }

  assert {
    condition     = output.tags["customTag"] == "value"
    error_message = "extra_tags should be merged in, not replace the generated set"
  }
}

run "qa_and_uat_are_accepted" {
  command = plan

  variables {
    environment = "qa"
  }

  assert {
    condition     = output.names["resource_group"] == "rg-payments-qa-weu-001"
    error_message = "qa is a real environment code on many estates, got ${output.names["resource_group"]}"
  }
}

run "uat_is_accepted" {
  command = plan

  variables {
    environment = "uat"
  }

  assert {
    condition     = output.names["resource_group"] == "rg-payments-uat-weu-001"
    error_message = "Got ${output.names["resource_group"]}"
  }
}

run "environment_shape_is_enforced" {
  command = plan

  variables {
    environment = "Production-East"
  }

  # Uppercase and dashes would break the compacted name forms.
  expect_failures = [
    var.environment,
  ]
}

run "invalid_workload_is_rejected" {
  command = plan

  variables {
    workload = "Payments-Team"
  }

  # Uppercase and dashes break the compacted forms (storage, registry), so this must
  # fail at plan rather than produce an invalid Azure name at apply.
  expect_failures = [
    var.workload,
  ]
}
