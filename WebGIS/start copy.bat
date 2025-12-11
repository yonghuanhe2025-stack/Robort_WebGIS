@echo off
title Path UI 本地服务启动

REM ================== 1. 切换到脚本所在目录 ==================
REM 如果项目不在本 bat 同一目录，可以改成固定路径：
REM   cd /d F:\外包\徐洋\WebGIS
cd /d "%~dp0"

echo ==========================================
echo   Path UI 本地服务启动脚本
echo ==========================================
echo 1) 激活 conda 环境（gis_env，如存在）
echo 2) 启动 MQTT 后端：backend_mqtt.py
echo 3) 启动本地 HTTP 服务：python -m http.server 8000
echo 4) 自动用浏览器打开：http://127.0.0.1:8000/index.html
echo ------------------------------------------
echo 当前目录：%cd%
echo HTTP 端口：8000
echo ==========================================
echo.

REM ================== 2. 尝试激活 conda 环境 ==================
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

REM ================== 3. 检查 Python 命令 ==================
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

REM 生成一个简单的随机 token 用于 URL 参数，避免缓存
set "TS=%RANDOM%%RANDOM%"

REM ================== 4. 启动 MQTT 后端 ==================
echo.
echo 启动 MQTT 后端：%PY_CMD% backend_mqtt.py ...
start "MQTT Backend" %PY_CMD% backend_mqtt.py
echo MQTT 后端已在新窗口中启动。
echo.

REM ================== 5. 启动 HTTP 服务 ==================
echo 启动本地 HTTP 服务：%PY_CMD% -m http.server 8000 ...
start "Local HTTP Server" %PY_CMD% -m http.server 8000
echo HTTP 服务已在新窗口中启动（端口 8000）。
echo.

REM 稍等 3 秒再打开浏览器，给后端和 HTTP 服务一点启动时间
timeout /t 3 /nobreak >nul

REM ================== 6. 打开浏览器 ==================
set "URL=http://127.0.0.1:8000/index.html?_ts=%TS%"

REM 优先使用 Edge 的 InPrivate 模式，没有 Edge 就用默认浏览器
where msedge >nul 2>nul
if %errorlevel%==0 (
    echo 使用 Microsoft Edge 无痕模式打开：%URL%
    start "" msedge.exe --inprivate "%URL%"
) else (
    echo 未找到 msedge.exe，使用默认浏览器打开：%URL%
    start "" "%URL%"
)

echo.
echo 本地服务已启动并打开浏览器。
echo ------------------------------------------
echo - MQTT 后端窗口标题： "MQTT Backend"
echo - HTTP 服务窗口标题： "Local HTTP Server"
echo 如需停止服务，请分别关闭上述两个命令行窗口。
echo ------------------------------------------
echo 本窗口仅为启动脚本窗口，按任意键退出。
pause
