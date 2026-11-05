"""Tests for how train.py picks and builds its models."""
import pytest

from diseases import DISEASES, feature_columns
from train import candidates, choose_model, fit_model


def scores(**means):
    return {name: {"mean": mean, "std": 0.01} for name, mean in means.items()}


def rows(key, count):
    X, y = DISEASES[key]["loader"]()
    sample = X[feature_columns(key)].sample(count, random_state=0)
    return sample, y.loc[sample.index]


def test_a_tie_goes_to_the_simplest_model():
    # 0.001 is well inside one standard error of 0.01
    assert choose_model(scores(logistic_regression=0.849, svm=0.850)) == "logistic_regression"


def test_a_clear_win_beats_a_simpler_model():
    assert choose_model(scores(logistic_regression=0.80, svm=0.85)) == "svm"


@pytest.mark.parametrize("name", list(candidates("diabetes")))
def test_every_candidate_gives_probabilities(name):
    X, y = rows("diabetes", 200)
    _, grid = candidates("diabetes")[name]
    settings = {key.removeprefix("model__"): values[0] for key, values in grid.items()}
    probability = fit_model("diabetes", name, settings, X, y).predict_proba(X)[:, 1]
    assert ((probability >= 0) & (probability <= 1)).all()


def test_svm_scores_stay_balanced_on_a_rare_outcome():
    # Without balanced calibration, nearly every stroke score would fall below 0.5
    X, y = rows("stroke", 1500)
    probability = fit_model("stroke", "svm", {"C": 1, "gamma": 0.01}, X, y).predict_proba(X)[:, 1]
    assert (probability >= 0.5).mean() > 0.1
