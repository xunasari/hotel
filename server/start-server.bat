@echo off
chcp 65001 >nul
cd /d D:\hotel\server
sc query postgresql-x64-17 | find "RUNNING" >nul
if errorlevel 1 (
    echo Starting PostgreSQL 17 service...
    net start postgresql-x64-17
)
npm.cmd start
pause