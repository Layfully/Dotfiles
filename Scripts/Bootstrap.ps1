<#
.SYNOPSIS
Sets up a new machine from this clone. Run it once, in PowerShell 7, in a normal window (not as Administrator).

.DESCRIPTION
Installs chezmoi, runs `chezmoi init` (which asks for the machine's role and its Dev Drive), puts the age key in
place on a work machine and installs the single-file tools. Then it asks for administrator rights and runs
`chezmoi apply` in a second window: that links the configs and runs the setup scripts in home/.chezmoiscripts
(packages and Developer Mode, PowerShell modules, PowerToys), elevated so they run without UAC prompts.
After this, `chezmoi update` keeps the machine in sync.

Both questions are asked once. Pass them to answer ahead: -Role private, work or support; -DevDrive D: puts
the package caches on that Dev Drive, -DevDrive none leaves them where they are.

.EXAMPLE
pwsh -NoProfile -File Scripts/Bootstrap.ps1 -Role work -DevDrive D:
#>
#Requires -Version 7
param(
    # private: the base setup; work: adds the encrypted work overlay (needs the age key's passphrase);
    # support: only the shell and the support tools
    [ValidateSet('private', 'work', 'support')]
    [string]$Role,
    # The Dev Drive for the package caches, like D:, or none
    [string]$DevDrive
)

$repoRoot = Split-Path -Path $PSScriptRoot -Parent

# Installs a single-file tool (winget calls them portable) unless it is there already. Those go into the user's
# profile, and winget refuses that in an elevated process, so they can't be left to the elevated apply below.
function Install-PortablePackage([string] $Id) {
    winget install --id $Id --exact --source winget --no-upgrade --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
    switch ($LASTEXITCODE) {
        0 { return }
        0x8A150061 { return }  # already installed
        0x8A15007D { Write-Error "winget doesn't install $Id in a window running as Administrator. Run this script again in a normal window; it asks for administrator rights itself." }
        default { Write-Error "Installing $Id failed (winget exit code $_)." }
    }
    exit 1
}

#--- chezmoi ---
Install-PortablePackage 'twpayne.chezmoi'
$env:PATH = [System.Environment]::GetEnvironmentVariable("PATH", "Machine") + ";" +
            [System.Environment]::GetEnvironmentVariable("PATH", "User")
if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
    Write-Error "chezmoi was not found after installing it. Open a new terminal and run this script again."
    exit 1
}

#--- chezmoi init ---
# Writes ~/.config/chezmoi/chezmoi.toml from home/.chezmoi.toml.tmpl. The prompt texts must match the ones there.
$initArguments = @('init', '--source', $repoRoot)
if ($Role) { $initArguments += '--promptChoice', "Machine role (work adds the encrypted work overlay)=$Role" }
if ($DevDrive) { $initArguments += '--promptString', "Dev Drive for the package caches (a drive like D: or none)=$DevDrive" }
chezmoi @initArguments
if ($LASTEXITCODE -ne 0) {
    Write-Error "chezmoi init failed (exit code $LASTEXITCODE)."
    exit 1
}

#--- age key (work machines) ---
# The work overlay is encrypted with it. The other roles never decrypt anything, so they don't need the key.
# The repo holds the key itself encrypted with a passphrase (kept in Bitwarden); chezmoi asks for it here.
$role = (chezmoi data --format json | ConvertFrom-Json).role
$keyFile = Join-Path -Path $HOME -ChildPath ".config\chezmoi\key.txt"
if ($role -eq 'work' -and -not (Test-Path -LiteralPath $keyFile)) {
    Write-Host "This machine has the work role. Enter the age key's passphrase (in Bitwarden) to decrypt the work overlay." -ForegroundColor Cyan
    $null = New-Item -ItemType Directory -Path (Split-Path -Path $keyFile) -Force
    chezmoi age decrypt --passphrase --output $keyFile (Join-Path -Path $repoRoot -ChildPath 'Config\age\key.txt.age')
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -LiteralPath $keyFile -ErrorAction SilentlyContinue
        Write-Error "Decrypting the age key failed. Run this script again, or put the key file at '$keyFile'."
        exit 1
    }
}

#--- Single-file tools ---
# The portable packages in Config/WinGet's lists. The apply below then finds them installed.
$portablePackages = @('junegunn.fzf', 'JesseDuffield.lazygit', 'dandavison.delta', 'ajeetdsouza.zoxide')
if ($role -ne 'support') { $portablePackages += 'Bitwarden.CLI' }
foreach ($id in $portablePackages) { Install-PortablePackage $id }

#--- chezmoi apply ---
# Elevated: linking the configs needs it until Developer Mode is on, and the installers then don't each ask for it
$isAdministrator = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] 'Administrator')
if ($isAdministrator) {
    # Where UAC is off (there is no other kind of window), or the tools above were installed already
    Write-Host "Running chezmoi apply (role: $role)..."
    chezmoi apply
    $applyExitCode = $LASTEXITCODE
}
else {
    Write-Host "Running chezmoi apply (role: $role) in a second window, as Administrator. Accept the UAC prompt..."
    $elevatedCommand = "& '$((Get-Command chezmoi).Source)' apply; `$exitCode = `$LASTEXITCODE; Read-Host 'Finished. Press Enter to close this window'; exit `$exitCode"
    $applyExitCode = (Start-Process pwsh -Verb RunAs -ArgumentList '-NoProfile', '-Command', $elevatedCommand -Wait -PassThru).ExitCode
}
if ($applyExitCode -ne 0) {
    Write-Warning "chezmoi apply didn't finish without failures. Fix what it reported and run 'chezmoi apply' in a new terminal."
    exit 1
}
Write-Host "Setup complete. From now on, 'chezmoi update' pulls the repo and applies it." -ForegroundColor Green
Write-Host "Open a new terminal to load the profile and the updated PATH."
exit 0
