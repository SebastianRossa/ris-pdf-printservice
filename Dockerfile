FROM cgr.dev/chainguard/wolfi-base AS build

WORKDIR /app

# Install system libs needed at runtime (Pango stack). Do this in both build and final.
RUN apk update && apk add --no-cache --update-cache \
    python-3.12 \
    py3.12-pip \
    pango \
    fontconfig \
    freetype \
    cairo \
    cairo-gobject \
    harfbuzz

# Set up a venv to isolate installed dependencies
RUN python -m venv /app/.venv
ENV PATH="/app/.venv/bin:${PATH}"

# Use pyproject.toml for dependencies; include lock if present
COPY pyproject.toml ./
# If using a lockfile (uv.lock or poetry.lock), copy it to enable reproducible installs
# COPY uv.lock ./  # uncomment if using uv + lock
# COPY poetry.lock ./  # uncomment if using poetry lock to export first

# Choose one of the following approaches:
# A) Fast, resolver-cached: uv (available in latest-dev)
# RUN uv pip install --no-cache -e .  # if project is a PEP 517/518 build with [project] defined
# or for runtime-only dependencies from pyproject:
# RUN uv pip install --no-cache -r <(uv pip compile pyproject.toml)

# B) Generic PEP 517: pip will read pyproject when using -e . if configured
# If dependencies are listed in [project] dependencies, install the project editable:
RUN python -m pip install --upgrade pip
RUN pip install --no-cache-dir -e .

# 2) Copy application sources for build steps that may need them (if -e . expects package src)
COPY ./app ./app

# 3) Runtime stage: minimal, nonroot by default
# TODO pin sha256
FROM cgr.dev/chainguard/wolfi-base AS runtime
WORKDIR /app

# Install the same system libs required at runtime
RUN apk update && apk add --no-cache --update-cache \
    python-3.12 \
    py3.12-pip \
    pango \
    fontconfig \
    freetype \
    cairo \
    cairo-gobject \
    harfbuzz

# Drop privileges back to the default nonroot user
USER nonroot

# Copy virtual environment from build stage
COPY --from=build /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:${PATH}"

# Copy application code
COPY ./app ./app

# Expose port if desired
EXPOSE 8080

CMD ["python", "-m", "fastapi", "run", "app/main.py", "--host", "0.0.0.0", "--port", "8080"]