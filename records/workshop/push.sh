# push.sh [branch]: scans for secrets first; nothing is pushed unless the scan is clean
set -e; gitleaks git --no-banner --redact --log-opts=origin/main..HEAD; git push -u origin "${1:-HEAD}"
