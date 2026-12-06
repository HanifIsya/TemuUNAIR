"""Model-free regression tests for crop selection, abstention, and color gating."""
from contextlib import nullcontext
from types import SimpleNamespace
import threading

from PIL import Image
import pytest

import main


def vision(predictions):
    model = main.VisionModel.__new__(main.VisionModel)
    model.lock = threading.Lock()
    model.torch = SimpleNamespace(inference_mode=nullcontext)
    model.min_item_confidence = 0.5
    model.min_color_confidence = 0.5
    model.suggest_color = True
    model.items = main.ITEMS
    model.item_features = object()
    model.object_color_features = [object() for _ in main.ITEMS]
    model._crop_object = lambda image: image
    model._image_features = lambda image: object()
    calls = iter(predictions)
    model._best = lambda *_: next(calls)
    return model


def test_uncertain_item_never_suggests_a_name_color_or_search_description():
    result = vision([(0, 0.49)]).autofill(Image.new("RGB", (16, 16)))
    assert result == {
        "name": None, "category": None, "color": None, "attributes": [],
        "description": None, "confidence": 0.49,
    }


def test_other_personal_item_is_an_abstention_even_at_high_confidence():
    result = vision([(len(main.ITEMS) - 1, 0.99)]).autofill(Image.new("RGB", (16, 16)))
    assert result["name"] is None and result["description"] is None


def test_color_below_threshold_is_omitted_from_all_fields():
    result = vision([(17, 0.85), (5, 0.49)]).autofill(Image.new("RGB", (16, 16)))
    assert result["name"] == "Tas ransel"
    assert result["color"] is None
    assert result["attributes"] == []
    assert result["description"] == "Tas ransel"


def test_production_color_can_be_disabled_without_affecting_item_suggestions():
    model = vision([(17, 0.85)])
    model.suggest_color = False
    result = model.autofill(Image.new("RGB", (16, 16)))
    assert result["name"] == "Tas ransel"
    assert result["color"] is None and result["attributes"] == []
    assert result["description"] == "Tas ransel"


def test_confident_color_uses_object_specific_prompts():
    model = vision([(17, 0.85), (0, 0.7)])
    candidates = []
    predictions = iter([(17, 0.85), (0, 0.7)])
    def best(_, features):
        candidates.append(features)
        return next(predictions)
    model._best = best
    result = model.autofill(Image.new("RGB", (16, 16)))
    assert candidates == [model.item_features, model.object_color_features[17]]
    assert result["color"] == "hitam"
    assert result["description"] == "Tas ransel berwarna hitam"


class TensorValue:
    def __init__(self, value):
        self.value = value

    def __getitem__(self, _):
        return self

    def item(self):
        return self.value

    def tolist(self):
        return self.value


def box(label, confidence, xyxy):
    return SimpleNamespace(cls=TensorValue(label), conf=TensorValue(confidence), xyxy=TensorValue(xyxy))


def crop_model(boxes):
    result = SimpleNamespace(boxes=boxes, names={0: "dog", 1: "backpack", 2: "person"})
    model = main.VisionModel.__new__(main.VisionModel)
    model.detector = SimpleNamespace(predict=lambda *_args, **_kwargs: [result])
    return model


def test_crop_ignores_larger_animal_and_person():
    image = Image.new("RGB", (256, 256))
    model = crop_model([box(0, 0.99, [0, 0, 256, 256]), box(2, 0.99, [0, 0, 256, 256]), box(1, 0.8, [50, 60, 150, 180])])
    assert model._crop_object(image).size == (116, 138)


@pytest.mark.parametrize("boxes", [[], [box(0, 0.99, [0, 0, 256, 256])], [box(1, 0.2, [10, 10, 200, 200])], [box(1, 0.9, [0, 0, 10, 10])]])
def test_unsafe_crop_falls_back_to_full_image(boxes):
    image = Image.new("RGB", (256, 256))
    assert crop_model(boxes)._crop_object(image) is image


@pytest.mark.parametrize("value", ["-0.1", "1.1", "nan", "inf", "invalid"])
def test_confidence_threshold_rejects_invalid_config(monkeypatch, value):
    monkeypatch.setenv("AI_MIN_COLOR_CONFIDENCE", value)
    with pytest.raises((RuntimeError, ValueError)):
        main.confidence_threshold("AI_MIN_COLOR_CONFIDENCE")
