from hashlib import sha256

from proofmesh_inference.model import DeterministicMockModel


def test_mock_model_produces_deterministic_output() -> None:
    model = DeterministicMockModel()

    first = model.infer_text("hello")
    second = model.infer_text("hello")

    assert first == second
    assert first.text == sha256("hello0.1.0".encode("utf-8")).hexdigest()
    assert first.model_id == "proofmesh-mock-model"
    assert first.model_version == "0.1.0"


def test_mock_model_output_changes_when_input_changes() -> None:
    model = DeterministicMockModel()

    assert model.infer_text("hello").digest != model.infer_text("goodbye").digest


def test_mock_model_output_changes_when_version_changes() -> None:
    first_model = DeterministicMockModel(model_version="0.1.0")
    second_model = DeterministicMockModel(model_version="0.2.0")

    assert first_model.infer_text("hello").digest != second_model.infer_text("hello").digest
