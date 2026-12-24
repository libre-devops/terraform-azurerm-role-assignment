policytest {
  targets = ["role_assignment.policy.hcl"]
}

locals {
  roles = "/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.Authorization/roleDefinitions"

  # The condition this module adds to a role that can grant access.
  guard = <<EOT
(
 (
  !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
 )
 OR
 (
  @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidNotEquals {8e3af657-a8ff-443c-a75c-2fe8c4bcb635, f58310d9-a9f6-439a-9e8d-f62e7b41a168, 18d7d88d-d35e-4fb5-a5c3-7773c20a72d9}
 )
)
AND
(
 (
  !(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})
 )
 OR
 (
  @Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidNotEquals {8e3af657-a8ff-443c-a75c-2fe8c4bcb635, f58310d9-a9f6-439a-9e8d-f62e7b41a168, 18d7d88d-d35e-4fb5-a5c3-7773c20a72d9}
 )
)
EOT

  # A condition that says nothing about role assignments.
  blobs_only = "@Resource[Microsoft.Storage/storageAccounts/blobServices/containers:name] StringEquals 'example'"
}

# What the module builds when only the required inputs are given. The role is Reader, by name.
resource "azurerm_role_assignment" "module_defaults" {
  attrs = {
    role_definition_name = "Reader"
    role_definition_id   = null
    condition            = null
  }
}

# The same for Owner: the module adds the condition by itself.
resource "azurerm_role_assignment" "module_defaults_for_owner" {
  attrs = {
    role_definition_name = "Owner"
    role_definition_id   = null
    condition            = local.guard
  }
}

resource "azurerm_role_assignment" "owner_by_id_constrained" {
  attrs = {
    role_definition_name = null
    role_definition_id   = "${local.roles}/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
    condition            = local.guard
  }
}

# The id of Reader.
resource "azurerm_role_assignment" "ordinary_role_by_id" {
  attrs = {
    role_definition_name = null
    role_definition_id   = "${local.roles}/acdd72a7-3385-48ef-bd42-f606fba81ae7"
    condition            = null
  }
}

resource "azurerm_role_assignment" "owner_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = "Owner"
    role_definition_id   = null
    condition            = null
  }
}

# The policy compares names and ids without case.
resource "azurerm_role_assignment" "owner_in_lower_case" {
  expect_failure = true
  attrs = {
    role_definition_name = "owner"
    role_definition_id   = null
    condition            = null
  }
}

resource "azurerm_role_assignment" "user_access_administrator_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = "User Access Administrator"
    role_definition_id   = null
    condition            = null
  }
}

resource "azurerm_role_assignment" "rbac_administrator_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = "Role Based Access Control Administrator"
    role_definition_id   = null
    condition            = null
  }
}

resource "azurerm_role_assignment" "owner_by_id_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = null
    role_definition_id   = "${local.roles}/8E3AF657-A8FF-443C-A75C-2FE8C4BCB635"
    condition            = null
  }
}

resource "azurerm_role_assignment" "user_access_administrator_by_id_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = null
    role_definition_id   = "${local.roles}/18d7d88d-d35e-4fb5-a5c3-7773c20a72d9"
    condition            = null
  }
}

resource "azurerm_role_assignment" "rbac_administrator_by_id_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_name = null
    role_definition_id   = "${local.roles}/f58310d9-a9f6-439a-9e8d-f62e7b41a168"
    condition            = null
  }
}

resource "azurerm_role_assignment" "owner_with_another_condition" {
  expect_failure = true
  attrs = {
    role_definition_name = "Owner"
    role_definition_id   = null
    condition            = local.blobs_only
  }
}

# What the module builds for assignment_type pim_eligible with no other optional input. The role is Contributor.
resource "azurerm_pim_eligible_role_assignment" "module_defaults" {
  attrs = {
    role_definition_id = "${local.roles}/b24988ac-6180-42a0-ab88-20f7382dd24c"
    condition          = null
  }
}

# The same for Owner: the module adds the condition by itself.
resource "azurerm_pim_eligible_role_assignment" "module_defaults_for_owner" {
  attrs = {
    role_definition_id = "${local.roles}/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
    condition          = local.guard
  }
}

resource "azurerm_pim_eligible_role_assignment" "owner_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_id = "${local.roles}/8E3AF657-A8FF-443C-A75C-2FE8C4BCB635"
    condition          = null
  }
}

resource "azurerm_pim_eligible_role_assignment" "user_access_administrator_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_id = "${local.roles}/18d7d88d-d35e-4fb5-a5c3-7773c20a72d9"
    condition          = null
  }
}

resource "azurerm_pim_eligible_role_assignment" "rbac_administrator_unconstrained" {
  expect_failure = true
  attrs = {
    role_definition_id = "${local.roles}/f58310d9-a9f6-439a-9e8d-f62e7b41a168"
    condition          = null
  }
}

resource "azurerm_pim_eligible_role_assignment" "owner_with_another_condition" {
  expect_failure = true
  attrs = {
    role_definition_id = "${local.roles}/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
    condition          = local.blobs_only
  }
}

# The module has no default for actions: this is a role that names the one it needs.
resource "azurerm_role_definition" "named_actions" {
  attrs = {
    permissions = [{ actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"] }]
  }
}

# A wildcard inside one resource provider is not Owner.
resource "azurerm_role_definition" "wildcard_in_one_provider" {
  attrs = {
    permissions = [{ actions = ["Microsoft.Insights/alertRules/*"] }]
  }
}

# A role with data actions only: the module sends an empty list for actions.
resource "azurerm_role_definition" "data_actions_only" {
  attrs = {
    permissions = [{ actions = [] }]
  }
}

# The same in a resource block that leaves actions out.
resource "azurerm_role_definition" "no_actions" {
  attrs = {
    permissions = [{ actions = null }]
  }
}

# The permissions block is optional.
resource "azurerm_role_definition" "no_permissions" {
  attrs = {
    permissions = []
  }
}

resource "azurerm_role_definition" "every_action" {
  expect_failure = true
  attrs = {
    permissions = [{ actions = ["*"] }]
  }
}

resource "azurerm_role_definition" "every_action_in_a_second_block" {
  expect_failure = true
  attrs = {
    permissions = [
      { actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"] },
      { actions = ["*"] },
    ]
  }
}
