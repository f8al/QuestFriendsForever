# Run from the repository root after choosing tags only on CurseForge.
$ErrorActionPreference = 'Stop'
$repo = 'f8al/QuestFriendsForever'
$endpoint = "repos/$repo/hooks"
$target = 'https://www.curseforge.com/api/projects/1912633/package'
if ((git remote get-url origin) -ne "https://github.com/$repo.git" -or (git branch --show-current) -ne 'main') {
    throw 'Run this from the QuestFriendsForever main branch with the HTTPS origin.'
}
if ($env:GH_DEBUG) { throw 'Disable GitHub CLI debug logging before setup.' }
if ((git status --porcelain) -or $LASTEXITCODE) { throw 'Commit local changes before setup.' }
$admin = gh api "repos/$repo" --jq '.permissions.admin'
if ($LASTEXITCODE -or $admin -ne 'true') { throw 'Sign in with gh auth login using the repository administrator account.' }
$existing = gh api $endpoint --paginate --jq '.[] | .config.url'
if ($LASTEXITCODE) { throw 'Unable to check existing hooks.' }
if ($existing -match '/api/projects/1912633/package') { throw 'A CurseForge hook already exists. Check it in GitHub before making changes.' }
git -c push.followTags=false push origin main
if ($LASTEXITCODE) { throw 'Push failed. No webhook created.' }
$token = Read-Host 'Enter a dedicated CurseForge API token' -AsSecureString
if (!$token.Length) { throw 'No token entered.' }
try {
    $value = [System.Net.NetworkCredential]::new('', $token).Password
    $config = @{url=($target + '?token=' + [uri]::EscapeDataString($value)); content_type='form'; insecure_ssl='0'}
    $body = @{name='web'; active=$true; events=@('push'); config=$config} | ConvertTo-Json -Depth 4 -Compress
    $hook = $body | gh api $endpoint --method POST --input - --jq '.id' 2>$null
    if ($LASTEXITCODE -or !$hook) { throw 'Webhook creation failed. Check GitHub webhook permissions and existing hooks.' }
    Write-Output "Created GitHub push webhook $hook. Check its delivery status before tagging."
} finally {
    $body=$config=$value=$null
    $token.Dispose()
}
