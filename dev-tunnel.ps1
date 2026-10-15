Write-Host "Membuka SSH Tunnel ke VPS (azure-uls:5433 -> localhost:5433)..." -ForegroundColor Cyan
Write-Host "Biarkan jendela ini terbuka selama development. Tekan Ctrl+C untuk menutup." -ForegroundColor Yellow
ssh -N -L 5433:127.0.0.1:5432 azure-uls
