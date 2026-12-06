param([Parameter(Mandatory=$true)][string]$Manifest,[Parameter(Mandatory=$true)][string]$TemporaryPassword,[Parameter(Mandatory=$true)][string]$ResultPath)
$ErrorActionPreference='Stop'
$baseUrl='https://mkgdeunylrmuogrfmdnq.supabase.co'
$keyOutput=supabase projects api-keys --project-ref mkgdeunylrmuogrfmdnq --output json
if ($LASTEXITCODE -ne 0) {throw 'Cannot obtain public key.'}
$keys=@($keyOutput|ConvertFrom-Json)
$anon=($keys|Where-Object {$_.name -eq 'anon'}|Select-Object -First 1).api_key
if (-not $anon) {throw 'Public key unavailable.'}
$results=@()
foreach($person in @(Get-Content -Raw -LiteralPath $Manifest|ConvertFrom-Json)) {
  $session=Invoke-RestMethod -Method Post -Uri "$baseUrl/auth/v1/token?grant_type=password" -Headers @{apikey=$anon} -ContentType 'application/json' -Body (@{email=$person.correo;password=$TemporaryPassword}|ConvertTo-Json)
  $headers=@{apikey=$anon;Authorization="Bearer $($session.access_token)"}
  try {
    $self=@(Invoke-RestMethod -Uri "$baseUrl/rest/v1/v_persona?usuario_id=eq.$($session.user.id)&select=id" -Headers $headers)
    if($self.Count -ne 1 -or $self[0].id -ne $person.persona_id) {throw "Own identity not resolved: $($person.nombre)"}
    $churches=@(Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_mis_iglesias_detalle" -Headers $headers -ContentType 'application/json' -Body '{}' | ForEach-Object {$_})
    $membership=Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_mi_membresia_incompleta" -Headers $headers -ContentType 'application/json' -Body '{}'
    $roles=@()
    foreach($church in $churches){
      $role=Invoke-RestMethod -Method Post -Uri "$baseUrl/rest/v1/rpc/fn_mis_roles_dashboard" -Headers $headers -ContentType 'application/json' -Body (@{p_iglesia_id=$church.id}|ConvertTo-Json)
      $roles+=@{iglesia_id=$church.id;roles=$role}
    }
    $results+=[pscustomobject]@{nombre=$person.nombre;login_ok=$true;identidad_ok=$true;iglesias=$churches.Count;membresia_pendiente=($null -ne $membership);roles=$roles}
    Write-Output "Ingreso verificado: $($person.nombre); iglesias accesibles: $($churches.Count)"
  } finally {
    Invoke-RestMethod -Method Post -Uri "$baseUrl/auth/v1/logout?scope=local" -Headers $headers | Out-Null
    $session=$null;$headers=$null
  }
}
$results|ConvertTo-Json -Depth 12|Set-Content -LiteralPath $ResultPath -Encoding utf8
$TemporaryPassword=$null;$anon=$null;$keys=$null;$keyOutput=$null
