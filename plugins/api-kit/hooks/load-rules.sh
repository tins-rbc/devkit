#!/bin/sh
# Print the API rules into the session, but only in a project that uses FastAPI:
# pyproject.toml in the project folder or one level down (e.g. backend/).
dir="${CLAUDE_PROJECT_DIR:-$PWD}"

for file in "$dir/pyproject.toml" "$dir"/*/pyproject.toml; do
  if [ -f "$file" ] && grep -qi 'fastapi' "$file"; then
    cat "${CLAUDE_PLUGIN_ROOT}/rules/CLAUDE.md"
    exit 0
  fi
done
exit 0
