@{
    RootModule        = 'OfflineServicing.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'e3d69c8b-f995-43d7-992b-9e27608b764c'
    Author            = "Darien's Tips"
    Description       = 'Inspect offline Windows Server images and apply explicitly selected update packages.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @('Get-OfflineServerImage', 'Add-OfflineServerPackage')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
}
