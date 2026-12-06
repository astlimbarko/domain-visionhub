param(
  [Parameter(Mandatory=$true)][string]$Manifest,
  [string]$TemporaryPassword,
  [Parameter(Mandatory=$true)][string]$ResultPath,
  [switch]$PreflightOnly
)
$ErrorActionPreference = 'Stop'
$projectRef = 'mkgdeunylrmuogrfmdnq'
$baseUrl = "https://$projectRef.supabase.co"
$people = @(Get-Content -Raw -LiteralPath $Manifest | ConvertFrom-Json)
if ($people.Count -ne 10 -or ($people.persona_id | Sort-Object -Unique).Count -ne 10) { throw 'Expected ten unique approved identities.' }
if (-not $PreflightOnly -and $TemporaryPassword.Length -lt 8) { throw 'Temporary password is too short.' }
# Keep credentials in process memory only; never emit CLI key output.
$keyOutput = supabase projects api-keys --project-ref $projectRef --reveal --output json
if ($LASTEXITCODE -ne 0) { throw 'Supabase administrative session unavailable.' }
$keys = @($keyOutput | ConvertFrom-Json)
$adminEntry = $keys | Where-Object { $_.name -eq 'service_role' -and $_.api_key } | Select-Object -First 1
if (-not $adminEntry) { throw 'Administrative API key unavailable.' }
$adminHeaders = @{ apikey=$adminEntry.api_key; Authorization="Bearer $($adminEntry.api_key)" }
# Preflight the entire batch before creating any account. The service-only RPC
# validates the private registry, email, existing accounts and identity links.
$ready = @()
foreach ($person in $people) {
  $record = Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_vincular_cuenta_apoyo" -Headers $adminHeaders -ContentType 'application/json' -Body (@{p_persona_id=$person.persona_id}|ConvertTo-Json)
  if ($record.correo.ToLowerInvariant() -ne $person.correo.ToLowerInvariant()) { throw "Email changed: $($person.nombre)" }
  $ready += @{person=$person;record=$record}
}
if ($PreflightOnly) { Write-Output "Prevalidacion aprobada: $($ready.Count) identidades."; return }
$results = @()
foreach ($item in $ready) {
  $person=$item.person
  if ($item.record.estado -eq 'already_linked') {
    $results += [pscustomobject]@{persona_id=$person.persona_id;nombre=$person.nombre;usuario_id=$item.record.usuario_id;estado='already_linked'}
    continue
  }
  $body = @{
    email=$person.correo; password=$TemporaryPassword; email_confirm=$true
    app_metadata=@{debe_cambiar_contrasena=$true}
    user_metadata=@{invitado_por_admin=$true}
  } | ConvertTo-Json -Depth 5
  $created = Invoke-RestMethod -Method Post -Uri "$baseUrl/auth/v1/admin/users" -Headers $adminHeaders -ContentType 'application/json' -Body $body
  $uid = $created.id
  if (-not $uid -and $created.user) { $uid = $created.user.id }
  if (-not $uid) { throw "Creation did not return an identity: $($person.nombre)" }
  try {
    $linked = Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_vincular_cuenta_apoyo" -Headers $adminHeaders -ContentType 'application/json' -Body (@{p_persona_id=$person.persona_id;p_usuario_id=$uid}|ConvertTo-Json)
    if ($linked.estado -ne 'linked' -or $linked.usuario_id -ne $uid) { throw 'Unexpected linkage result.' }
  } catch {
    # Check whether a timed-out call actually committed before compensating.
    $confirmed=$false
    try {
      $check=Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_vincular_cuenta_apoyo" -Headers $adminHeaders -ContentType 'application/json' -Body (@{p_persona_id=$person.persona_id}|ConvertTo-Json)
      $confirmed=($check.estado -eq 'already_linked' -and $check.usuario_id -eq $uid)
    } catch { $confirmed=$false }
    if (-not $confirmed) {
      # Delete only the account created in this iteration. No existing account
      # is deleted or reset; database foreign keys also protect linked people.
      Invoke-RestMethod -Method Delete -Uri "$baseUrl/auth/v1/admin/users/$uid" -Headers $adminHeaders | Out-Null
      throw "New account rolled back after failed linkage: $($person.nombre)"
    }
  }
  $entry = [pscustomobject]@{persona_id=$person.persona_id;nombre=$person.nombre;usuario_id=$uid;estado='created_and_linked'}
  $results += $entry
  $results | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $ResultPath -Encoding utf8
  Write-Output "Cuenta creada y vinculada: $($person.nombre)"
}
$adminHeaders=$null; $keys=$null; $adminEntry=$null; $keyOutput=$null; $TemporaryPassword=$null
Write-Output "Completadas: $($results.Count) cuentas. No se modificaron cuentas anteriores."
