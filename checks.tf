# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They surface configuration that would silently do the wrong thing.

# An entry with no principals expands to nothing, which is almost always a mistake.
check "entries_have_principals" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : length(e.principal_ids) > 0])
    error_message = "These role_assignments entries set no principal_ids and create nothing: ${join(", ", [for label, e in var.role_assignments : label if length(e.principal_ids) == 0])}."
  }
}

# pim_active has no condition argument, so a condition set on such an entry is silently ignored.
check "pim_active_condition_ignored" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : !(e.assignment_type == "pim_active" && e.condition != null)])
    error_message = "These pim_active entries set a condition, which azurerm_pim_active_role_assignment does not support and will ignore: ${join(", ", [for label, e in var.role_assignments : label if e.assignment_type == "pim_active" && e.condition != null])}."
  }
}

# The delegation guard needs a condition, so it cannot apply to pim_active.
check "guard_only_where_supported" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : !(e.assignment_type == "pim_active" && coalesce(e.constrain_delegation, false))])
    error_message = "These pim_active entries request constrain_delegation, but pim_active has no condition to carry the guard: ${join(", ", [for label, e in var.role_assignments : label if e.assignment_type == "pim_active" && coalesce(e.constrain_delegation, false)])}. Use pim_eligible or permanent for a guarded privileged grant."
  }
}

# A passthrough name cannot be reused across the several assignments a multi-expansion entry creates,
# so the module only applies it to single-assignment entries. Warn when it is dropped.
check "name_only_on_single_expansion" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : !(e.assignment_type == "permanent" && e.name != null && (length(e.role_names) + length(e.role_ids) + length(e.role_definition_keys)) * length(e.principal_ids) > 1)])
    error_message = "These permanent entries set name but expand to more than one assignment, so name is ignored (names must be unique): ${join(", ", [for label, e in var.role_assignments : label if e.assignment_type == "permanent" && e.name != null && (length(e.role_names) + length(e.role_ids) + length(e.role_definition_keys)) * length(e.principal_ids) > 1])}."
  }
}

# justification, ticket and schedule belong to PIM. A permanent assignment ignores them, so an entry
# that sets schedule without a PIM assignment_type does not expire.
check "pim_arguments_need_a_pim_type" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : !(e.assignment_type == "permanent" && (e.justification != null || e.ticket != null || e.schedule != null))])
    error_message = "These permanent entries set justification, ticket or schedule, which only PIM assignments take: ${join(", ", [for label, e in var.role_assignments : label if e.assignment_type == "permanent" && (e.justification != null || e.ticket != null || e.schedule != null)])}. They are ignored and the assignment does not expire. Set assignment_type to pim_active or pim_eligible."
  }
}

# The PIM resources take no name, description, principal_type, delegated identity or AAD check.
check "permanent_arguments_need_a_permanent_type" {
  assert {
    condition     = alltrue([for e in values(var.role_assignments) : !(e.assignment_type != "permanent" && (e.name != null || e.description != null || e.principal_type != null || e.delegated_managed_identity_resource_id != null || e.skip_service_principal_aad_check != null))])
    error_message = "These PIM entries set name, description, principal_type, delegated_managed_identity_resource_id or skip_service_principal_aad_check, which only permanent assignments take and PIM ignores: ${join(", ", [for label, e in var.role_assignments : label if e.assignment_type != "permanent" && (e.name != null || e.description != null || e.principal_type != null || e.delegated_managed_identity_resource_id != null || e.skip_service_principal_aad_check != null)])}."
  }
}

# A custom role granting the control-plane wildcard action is an Owner-equivalent under a different
# name, which defeats the point of a scoped custom role and evades reviews that look for Owner.
check "custom_roles_avoid_wildcard_actions" {
  assert {
    condition     = alltrue([for d in values(var.role_definitions) : !contains(d.permissions.actions, "*")])
    error_message = "These role_definitions grant the wildcard action * (an Owner-equivalent); prefer explicit actions: ${join(", ", [for name, d in var.role_definitions : name if contains(d.permissions.actions, "*")])}."
  }
}
