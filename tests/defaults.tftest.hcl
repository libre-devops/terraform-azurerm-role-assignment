# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no features
# block, and no cloud calls are needed (PIM here needs no Entra ID P2):
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

# Default-on delegation guard: privileged roles are guarded, ordinary roles are not.
run "guard_defaults_on_for_privileged" {
  command = plan

  variables {
    role_assignments = {
      reader = {
        scope         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids = ["11111111-1111-1111-1111-111111111111"]
        role_names    = ["Reader"]
      }
      owner = {
        scope         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids = ["22222222-2222-2222-2222-222222222222"]
        role_names    = ["Owner"]
      }
    }
  }

  assert {
    condition     = azurerm_role_assignment.this["reader|r0|p0"].condition == null
    error_message = "A non-privileged role (Reader) should not receive the delegation guard."
  }

  assert {
    condition     = azurerm_role_assignment.this["owner|r0|p0"].condition != null
    error_message = "A privileged role (Owner) should receive the delegation guard by default."
  }

  assert {
    condition     = azurerm_role_assignment.this["owner|r0|p0"].condition_version == "2.0"
    error_message = "The guard condition must set condition_version 2.0."
  }
}

# The guard can be opted out per assignment.
run "guard_opts_out" {
  command = plan

  variables {
    role_assignments = {
      owner = {
        scope                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids        = ["22222222-2222-2222-2222-222222222222"]
        role_names           = ["Owner"]
        constrain_delegation = false
      }
    }
  }

  assert {
    condition     = azurerm_role_assignment.this["owner|r0|p0"].condition == null
    error_message = "constrain_delegation = false should suppress the guard even for a privileged role."
  }
}

# A privileged role identified by its definition id (not name) is still guarded.
run "guard_detects_privileged_by_id" {
  command = plan

  variables {
    role_assignments = {
      byid = {
        scope         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids = ["33333333-3333-3333-3333-333333333333"]
        role_ids      = ["/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.Authorization/roleDefinitions/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"]
      }
    }
  }

  assert {
    condition     = azurerm_role_assignment.this["byid|r0|p0"].condition != null
    error_message = "A privileged role given by definition id (Owner GUID) should be guarded."
  }
}

# One entry expands over principal_ids x roles.
run "cartesian_expansion" {
  command = plan

  variables {
    role_assignments = {
      multi = {
        scope         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids = ["11111111-1111-1111-1111-111111111111", "22222222-2222-2222-2222-222222222222"]
        role_names    = ["Reader", "Contributor"]
      }
    }
  }

  assert {
    condition     = length(azurerm_role_assignment.this) == 4
    error_message = "Two principals x two roles should create four assignments."
  }

  assert {
    condition     = azurerm_role_assignment.this["multi|r1|p1"].role_definition_name == "Contributor"
    error_message = "Index-based keys should map r1 to the second role and p1 to the second principal."
  }
}

# PIM active: a separate resource, resolved role definition id, schedule and ticket.
run "pim_active" {
  command = plan

  variables {
    role_assignments = {
      pa = {
        scope           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids   = ["11111111-1111-1111-1111-111111111111"]
        role_names      = ["Reader"]
        assignment_type = "pim_active"
        justification   = "temporary access"
        ticket          = { number = "INC1", system = "snow" }
        schedule        = { expiration = { duration_hours = 8 } }
      }
    }
  }

  assert {
    condition     = length(azurerm_pim_active_role_assignment.this) == 1 && length(azurerm_role_assignment.this) == 0
    error_message = "assignment_type pim_active should create only a PIM active assignment."
  }

  assert {
    condition     = azurerm_pim_active_role_assignment.this["pa|r0|p0"].justification == "temporary access"
    error_message = "The justification should flow through to the PIM active assignment."
  }
}

# PIM eligible: a privileged eligible role is guarded (this resource supports a condition).
run "pim_eligible_guarded" {
  command = plan

  variables {
    role_assignments = {
      pe = {
        scope           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids   = ["44444444-4444-4444-4444-444444444444"]
        role_names      = ["Owner"]
        assignment_type = "pim_eligible"
      }
    }
  }

  assert {
    condition     = length(azurerm_pim_eligible_role_assignment.this) == 1
    error_message = "assignment_type pim_eligible should create a PIM eligible assignment."
  }

  assert {
    condition     = azurerm_pim_eligible_role_assignment.this["pe|r0|p0"].condition != null
    error_message = "A privileged eligible role should carry the delegation guard condition."
  }
}

run "creates_custom_role_definition_with_defaults" {
  command = plan

  variables {
    role_definitions = {
      "Tag Reader (test)" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"]
        }
      }
    }
  }

  assert {
    condition     = azurerm_role_definition.this["Tag Reader (test)"].name == "Tag Reader (test)"
    error_message = "The custom role name should come from the map key."
  }

  assert {
    condition     = azurerm_role_definition.this["Tag Reader (test)"].assignable_scopes == tolist(["/subscriptions/00000000-0000-0000-0000-000000000000"])
    error_message = "assignable_scopes should default to the definition's own scope."
  }
}

run "assigns_custom_role_by_definition_key" {
  command = plan

  variables {
    role_definitions = {
      "Tag Reader (test)" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"]
        }
      }
    }
    role_assignments = {
      custom = {
        scope                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids        = ["11111111-1111-1111-1111-111111111111"]
        role_definition_keys = ["Tag Reader (test)"]
      }
      custom_pim = {
        scope                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids        = ["11111111-1111-1111-1111-111111111111"]
        role_definition_keys = ["Tag Reader (test)"]
        assignment_type      = "pim_eligible"
      }
    }
  }

  assert {
    condition     = length(azurerm_role_assignment.this) == 1 && length(azurerm_pim_eligible_role_assignment.this) == 1
    error_message = "role_definition_keys should expand to both permanent and PIM assignments."
  }

  assert {
    condition     = length(azurerm_role_definition.this) == 1
    error_message = "The referenced custom role definition should be created."
  }
}

run "rejects_unknown_role_definition_key" {
  command = plan

  variables {
    role_assignments = {
      bad = {
        scope                = "/subscriptions/00000000-0000-0000-0000-000000000000"
        principal_ids        = ["11111111-1111-1111-1111-111111111111"]
        role_definition_keys = ["Does Not Exist"]
      }
    }
  }

  expect_failures = [var.role_assignments]
}

run "rejects_role_definition_without_grants" {
  command = plan

  variables {
    role_definitions = {
      "Empty Role" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          not_actions = ["Microsoft.Authorization/*/write"]
        }
      }
    }
  }

  expect_failures = [var.role_definitions]
}

run "rejects_role_definition_with_bad_scope" {
  command = plan

  variables {
    role_definitions = {
      "Bad Scope" = {
        scope = "sub-id"
        permissions = {
          actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"]
        }
      }
    }
  }

  expect_failures = [var.role_definitions]
}

run "warns_on_wildcard_custom_role" {
  command = plan

  variables {
    role_definitions = {
      "Shadow Owner" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          actions = ["*"]
        }
      }
    }
  }

  expect_failures = [check.custom_roles_avoid_wildcard_actions]
}

# Every argument of a permanent assignment reaches the resource, the update timeout included.
run "permanent_arguments_pass_through" {
  command = plan

  variables {
    role_assignments = {
      full = {
        scope                                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids                          = ["11111111-1111-1111-1111-111111111111"]
        role_names                             = ["Reader"]
        name                                   = "33333333-3333-3333-3333-333333333333"
        description                            = "Reader for the test principal"
        principal_type                         = "ServicePrincipal"
        condition                              = "@Resource[Microsoft.Storage/storageAccounts:name] StringEquals 'stldoukstst001'"
        delegated_managed_identity_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ldo-uks-tst-001"
        skip_service_principal_aad_check       = true
        timeouts                               = { create = "20m", read = "4m", update = "20m", delete = "20m" }
      }
    }
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].name == "33333333-3333-3333-3333-333333333333"
    error_message = "name should reach an entry that makes one assignment."
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].description == "Reader for the test principal"
    error_message = "description should reach the assignment."
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].principal_type == "ServicePrincipal"
    error_message = "principal_type should reach the assignment."
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].condition_version == "2.0"
    error_message = "condition_version should default to 2.0 when a condition is set."
  }

  assert {
    condition     = endswith(azurerm_role_assignment.this["full|r0|p0"].delegated_managed_identity_resource_id, "/userAssignedIdentities/id-ldo-uks-tst-001")
    error_message = "delegated_managed_identity_resource_id should reach the assignment."
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].skip_service_principal_aad_check == true
    error_message = "skip_service_principal_aad_check should reach the assignment."
  }

  assert {
    condition     = azurerm_role_assignment.this["full|r0|p0"].timeouts.update == "20m"
    error_message = "The update timeout should reach the assignment."
  }
}

# The provider takes three principal types. The module refuses any other at plan, by label.
run "rejects_principal_type_the_provider_refuses" {
  command = plan

  variables {
    role_assignments = {
      device = {
        scope          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids  = ["11111111-1111-1111-1111-111111111111"]
        role_names     = ["Reader"]
        principal_type = "Device"
      }
    }
  }

  expect_failures = [var.role_assignments]
}

# A name on an entry that makes two assignments through role_definition_keys is dropped, with a warning.
run "warns_when_name_is_dropped_for_definition_keys" {
  command = plan

  variables {
    role_definitions = {
      "Tag Reader (test)" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          actions = ["Microsoft.Resources/tags/read"]
        }
      }
      "Group Reader (test)" = {
        scope = "/subscriptions/00000000-0000-0000-0000-000000000000"
        permissions = {
          actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"]
        }
      }
    }
    role_assignments = {
      named = {
        scope                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids        = ["11111111-1111-1111-1111-111111111111"]
        role_definition_keys = ["Tag Reader (test)", "Group Reader (test)"]
        name                 = "33333333-3333-3333-3333-333333333333"
      }
    }
  }

  expect_failures = [check.name_only_on_single_expansion]
}

# schedule on a permanent assignment does nothing, so the module says so.
run "warns_on_pim_arguments_on_a_permanent_assignment" {
  command = plan

  variables {
    role_assignments = {
      timed = {
        scope         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids = ["11111111-1111-1111-1111-111111111111"]
        role_names    = ["Reader"]
        schedule      = { expiration = { duration_hours = 8 } }
      }
    }
  }

  expect_failures = [check.pim_arguments_need_a_pim_type]
}

# description on a PIM assignment does nothing, so the module says so.
run "warns_on_permanent_arguments_on_a_pim_assignment" {
  command = plan

  variables {
    role_assignments = {
      described = {
        scope           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        principal_ids   = ["11111111-1111-1111-1111-111111111111"]
        role_names      = ["Reader"]
        assignment_type = "pim_eligible"
        description     = "PIM takes no description"
      }
    }
  }

  expect_failures = [check.permanent_arguments_need_a_permanent_type]
}
