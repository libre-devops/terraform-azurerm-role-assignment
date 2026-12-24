# What this module asks of the roles that can grant access, and of custom roles. In an HCP Terraform or
# Terraform Enterprise policy set the policies check every azurerm_role_assignment,
# azurerm_pim_eligible_role_assignment and azurerm_role_definition in a plan, whichever module they come from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.2.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_role_assignment" "privileged_role_is_constrained" {
  enforcement_level = "advisory"

  locals {
    # A role is given by name or by id, and a plan does not know the other one yet. As text, the one it
    # does not know is "(unknown)", which matches nothing here and does not hold up the answer. After an
    # apply both are known, and the policy is judged again.
    role_name = core::lower(core::valuetostring(attrs.role_definition_name))
    role_id   = core::lower(core::valuetostring(attrs.role_definition_id))

    is_privileged = core::anytrue([
      for name, id in {
        "owner"                                   = "8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
        "user access administrator"               = "18d7d88d-d35e-4fb5-a5c3-7773c20a72d9"
        "role based access control administrator" = "f58310d9-a9f6-439a-9e8d-f62e7b41a168"
      } : local.role_name == name || core::endswith(local.role_id, id)
    ])

    # Any condition on role assignments will do. One on something else, such as blobs, will not.
    limits_role_assignments = attrs.condition != null ? core::contains_substring(core::lower(attrs.condition), "microsoft.authorization/roleassignments") : false
  }

  enforce {
    condition     = local.is_privileged ? local.limits_role_assignments : true
    error_message = "Set condition to limit the role assignments the holder can make and delete, so that a role that grants access is not handed on. The Libre DevOps role-assignment module does this unless constrain_delegation is false. Ignore this if the holder is meant to grant any role."
  }
}

resource_policy "azurerm_pim_eligible_role_assignment" "privileged_role_is_constrained" {
  enforcement_level = "advisory"

  locals {
    # Owner, User Access Administrator and Role Based Access Control Administrator.
    is_privileged = core::anytrue([
      for id in [
        "8e3af657-a8ff-443c-a75c-2fe8c4bcb635",
        "18d7d88d-d35e-4fb5-a5c3-7773c20a72d9",
        "f58310d9-a9f6-439a-9e8d-f62e7b41a168",
      ] : core::endswith(core::lower(attrs.role_definition_id), id)
    ])

    # Any condition on role assignments will do. One on something else, such as blobs, will not.
    limits_role_assignments = attrs.condition != null ? core::contains_substring(core::lower(attrs.condition), "microsoft.authorization/roleassignments") : false
  }

  enforce {
    condition     = local.is_privileged ? local.limits_role_assignments : true
    error_message = "Set condition to limit the role assignments the holder can make and delete, so that a role that grants access is not handed on. The Libre DevOps role-assignment module does this unless constrain_delegation is false. Ignore this if the holder is meant to grant any role."
  }
}

resource_policy "azurerm_role_definition" "no_wildcard_action" {
  enforcement_level = "advisory"

  enforce {
    condition = core::alltrue([
      for permission in attrs.permissions : permission.actions != null ? !core::contains(permission.actions, "*") : true
    ])
    error_message = "List the actions the role needs in place of * in actions, so that a custom role is not Owner under another name. Ignore this if not_actions takes away what the role must not do."
  }
}
