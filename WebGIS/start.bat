@echo off
title Path UI 本地服务启动

REM 1. 切换到脚本所在目录
cd /d "%~dp0"

echo ==========================================
echo   Path UI 本地服务启动脚本
echo ==========================================
echo 1) 激活 conda 环境（gis_env，如存在）
echo 2) 启动 MQTT 后端：backend_mqtt.py
echo 3) 启动本地 HTTP 服务：python -m http.server 8000
echo 4) 打开浏览器访问：http://127.0.0.1:8000/index.html
echo ==========================================
echo.

REM 2. 尝试激活 conda 环境
call conda --version >nul 2>nul
if %errorlevel%==0 (
    echo 检测到 conda，正在激活环境 gis_env ...
    call conda activate gis_env
    if %errorlevel% neq 0 (
        echo [警告] conda 环境 gis_env 激活失败，将使用当前 Python。
    ) else (
        echo conda 环境 gis_env 已激活。
    )
) else (
    echo [警告] 未检测到 conda 命令，将直接使用系统 Python。
)

REM 3. 检查 Python 命令
where python >nul 2>nul
if %errorlevel%==0 (
    set "PY_CMD=python"
) else (
    where py >nul 2>nul
    if %errorlevel%==0 (
        set "PY_CMD=py"
    ) else (
        echo [错误] 未找到 Python，请先安装 Python 并加入 PATH。
        echo        可到 https://www.python.org/ 下载。
        pause
        exit /b 1
    )
)

REM 生成随机 token，防止缓存
set "TS=%RANDOM%%RANDOM%"

REM 4. 启动 MQTT 后端（独立窗口）
echo 启动 MQTT 后端：%PY_CMD% backend_mqtt.py ...
start "MQTT Backend" %PY_CMD% backend_mqtt.py
echo MQTT 后端已在新窗口中启动。
echo.

REM 5. 启动 HTTP 服务（独立窗口）
echo 启动本地 HTTP 服务：%PY_CMD% -m http.server 8000 ...
start "Local HTTP Server" %PY_CMD% -m http.server 8000
echo HTTP 服务已在新窗口中启动（端口 8000）。
echo.

REM 稍等 3 秒
timeout /t 3 /nobreak >nul

REM 6. 打开浏览器访问 index.html，并等待浏览器关闭
set "URL=http://127.0.0.1:8000/index.html?_ts=%TS%"

where msedge >nul 2>nul
if %errorlevel%==0 (
    echo 使用 Microsoft Edge 打开：%URL%
    echo 关闭该浏览器窗口后，本启动窗口将自动退出。
    REM 使用独立用户数据目录，确保是单独的 Edge 实例，/WAIT 可以可靠等待
    set "USER_DATA=%TEMP%\edge_path_ui_%TS%"
    mkdir "%USER_DATA%" >nul 2>nul
    start "" /WAIT msedge.exe --user-data-dir="%USER_DATA%" --new-window "%URL%"
    REM 浏览器关了后，清理临时目录
    rmdir /s /q "%USER_DATA%" >nul 2>nul
) else (
    echo 未找到 msedge.exe，使用系统默认浏览器打开：%URL%
    echo 关闭浏览器后，本启动窗口也将自动退出。
    start "" /WAIT "%URL%"
)

echo 浏览器已关闭，本启动窗口自动退出。
exit /b 0
