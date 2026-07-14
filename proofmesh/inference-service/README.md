# ProofMesh Inference Service

FastAPI service for deterministic local inference and signed ProofMesh response
payloads. The service is built in small commits; endpoint behavior is introduced
after the project scaffold.

## Development

Install dependencies in an ignored virtual environment:

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -e ".[dev]"
pytest
```

Run the API locally:

```sh
uvicorn proofmesh_inference.main:app --reload
```
