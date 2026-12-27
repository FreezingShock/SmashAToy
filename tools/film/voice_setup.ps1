# Makes the voice model's own Python in one folder. Nothing outside the folder changes, and deleting the
# folder removes all of it.    powershell -ExecutionPolicy Bypass -File tools/film/voice_setup.ps1 <folder>
param([Parameter(Mandatory = $true)][string]$Folder)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
New-Item -ItemType Directory -Force $Folder | Out-Null
$Folder = (Resolve-Path $Folder).Path
$env:UV_PYTHON_INSTALL_DIR = "$Folder\python"
$env:UV_CACHE_DIR = "$Folder\cache"
$env:UV_PYTHON_PREFERENCE = "only-managed"
$env:UV_PYTHON_INSTALL_BIN = "0"
$env:UV_PYTHON_INSTALL_REGISTRY = "0"
$env:HF_HOME = "$Folder\cache\hf"
function Run { & $args[0] $args[1..($args.Count - 1)]; if ($LASTEXITCODE) { throw "$($args[0]) failed" } }

if (-not (Test-Path "$Folder\uv.exe")) {
	Invoke-WebRequest "https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip" -OutFile "$Folder\uv.zip"
	Expand-Archive "$Folder\uv.zip" $Folder -Force
	Remove-Item "$Folder\uv.zip"
}
$python = "$Folder\env\Scripts\python.exe"
if (-not (Test-Path $python)) { Run "$Folder\uv.exe" venv --python 3.12 "$Folder\env" }
Run "$Folder\uv.exe" pip install --python $python torch torchaudio --index-url https://download.pytorch.org/whl/cu128
Run "$Folder\uv.exe" pip install --python $python qwen-tts==0.1.1 soundfile
# Into plain folders: Hugging Face's own store needs symbolic links, which Windows refuses without Developer Mode.
foreach ($model in "VoiceDesign", "Base") {
	Run $python -c "from huggingface_hub import snapshot_download; print(snapshot_download('Qwen/Qwen3-TTS-12Hz-1.7B-$model', local_dir=r'$Folder\models\$model'))"
}
if (Test-Path "$Folder\models\hub") { Remove-Item -Recurse -Force "$Folder\models\hub" } # left by an earlier version of this script
Remove-Item -Recurse -Force "$Folder\cache"
Run $python -c "import torch, qwen_tts; print('READY', torch.__version__, torch.cuda.get_device_name(0))"
"{0:N1} GB in {1}" -f ((Get-ChildItem $Folder -Recurse -File | Measure-Object Length -Sum).Sum / 1GB), $Folder
