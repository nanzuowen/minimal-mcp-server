FROM python:3.12-slim

WORKDIR /app

COPY server.py .

ENV PIP_PROGRESS_BAR=off \
    PIP_NO_INPUT=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN pip install --no-cache-dir --progress-bar off \
    -i https://pypi.tuna.tsinghua.edu.cn/simple \
    "jsonschema==4.26.0" "rpds-py>=0.25.0" "mcp==2.3.0"

EXPOSE 11000

CMD ["python", "server.py"]
