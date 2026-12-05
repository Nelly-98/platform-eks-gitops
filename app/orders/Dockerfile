# --- Étape 1 : installation des dépendances ---
FROM python:3.12-slim AS build
WORKDIR /build
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# --- Étape 2 : image finale, sans les outils de build ---
FROM python:3.12-slim
LABEL org.opencontainers.image.source=https://github.com/nelly-98/platform-eks-gitops
RUN useradd --uid 10001 --create-home app
WORKDIR /srv
COPY --from=build /install /usr/local
COPY app ./app
USER 10001
EXPOSE 8080
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]