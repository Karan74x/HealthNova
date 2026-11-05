"""
Train the six disease-risk models.

    python train.py

For each disease:
  1. Hold out 20% of the data as a test set the models never see while training.
  2. Compare the classifiers from the MCA Machine Learning syllabus (KNN, decision
     tree, SVM, naive Bayes, logistic regression, bagging, boosting and random
     forest) on the remaining 80%. Each one's settings are tuned by grid search
     with 5-fold cross-validation, scored by ROC-AUC. See choose_model for how
     the winner is picked.
  3. Evaluate the winner once on the held-out test set. Those are the numbers
     reported in models/metrics.json.
  4. Refit the winner on all of the data and save it for the API.

Every model is a scikit-learn Pipeline, so missing-value imputation, scaling and
one-hot encoding are part of the saved model and are applied identically at
prediction time.
"""
import json
import math
import time
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import sklearn
from sklearn.calibration import CalibratedClassifierCV
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import (
    AdaBoostClassifier, BaggingClassifier, HistGradientBoostingClassifier, RandomForestClassifier,
)
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    accuracy_score, confusion_matrix, f1_score, precision_score, recall_score, roc_auc_score,
)
from sklearn.model_selection import GridSearchCV, StratifiedKFold, train_test_split
from sklearn.naive_bayes import GaussianNB
from sklearn.neighbors import KNeighborsClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import FunctionTransformer, OneHotEncoder, StandardScaler
from sklearn.svm import SVC
from sklearn.tree import DecisionTreeClassifier
from sklearn.utils.class_weight import compute_sample_weight

from diseases import DISEASES, categorical_columns, feature_columns, numeric_columns

MODEL_DIR = Path(__file__).resolve().parent / "models"
RANDOM_STATE = 42
CV_FOLDS = 5


def preprocessor(key):
    spec = DISEASES[key]
    numeric = numeric_columns(key)
    categorical = categorical_columns(key)
    logged = [c for c in spec["log_columns"] if c in numeric]
    plain = [c for c in numeric if c not in logged]

    transformers = []
    if plain:
        transformers.append(("numeric", Pipeline([
            ("impute", SimpleImputer(strategy="median")),
            ("scale", StandardScaler()),
        ]), plain))
    if logged:
        # Lab values such as enzymes are heavily skewed; a log keeps a handful
        # of extreme readings from dominating the linear model.
        transformers.append(("skewed", Pipeline([
            ("impute", SimpleImputer(strategy="median")),
            ("log", FunctionTransformer(np.log1p, feature_names_out="one-to-one")),
            ("scale", StandardScaler()),
        ]), logged))
    if categorical:
        transformers.append(("categorical", Pipeline([
            ("impute", SimpleImputer(strategy="most_frequent")),
            ("encode", OneHotEncoder(handle_unknown="ignore", sparse_output=False)),
        ]), categorical))
    return ColumnTransformer(transformers)


def candidates(key):
    """Every candidate as (pipeline, settings to tune). Simplest first, so that a
    tie in cross-validation goes to the easier model to explain.

    Each one treats the outcomes as equally important, so a rare outcome such as
    stroke (~5% of its dataset) is not ignored in favour of always predicting
    "no". KNN has no such option, so it is listed last and wins only outright.
    """
    balanced_tree = DecisionTreeClassifier(class_weight="balanced", random_state=RANDOM_STATE)
    models = {
        "logistic_regression": (
            LogisticRegression(max_iter=5000, class_weight="balanced"),
            {"C": [0.01, 0.1, 1, 10]},
        ),
        "naive_bayes": (
            GaussianNB(priors=[0.5, 0.5]),
            {"var_smoothing": [1e-9, 1e-3, 1e-2, 1e-1]},
        ),
        "decision_tree": (
            DecisionTreeClassifier(class_weight="balanced", random_state=RANDOM_STATE),
            {"max_depth": [3, 5, 8], "min_samples_leaf": [5, 10, 20]},
        ),
        "svm": (
            SVC(class_weight="balanced", random_state=RANDOM_STATE),
            {"C": [0.1, 1, 10], "gamma": ["scale", 0.01]},
        ),
        "random_forest": (
            RandomForestClassifier(
                n_estimators=300, class_weight="balanced", random_state=RANDOM_STATE),
            {"min_samples_leaf": [1, 4, 10], "max_features": ["sqrt", 0.5]},
        ),
        "bagging": (
            BaggingClassifier(balanced_tree, n_estimators=100, random_state=RANDOM_STATE),
            {"max_samples": [0.5, 1.0], "estimator__min_samples_leaf": [1, 4, 10]},
        ),
        "adaboost": (
            AdaBoostClassifier(
                DecisionTreeClassifier(max_depth=1, class_weight="balanced", random_state=RANDOM_STATE),
                random_state=RANDOM_STATE),
            {"n_estimators": [100, 300], "learning_rate": [0.05, 0.2, 1.0]},
        ),
        "gradient_boosting": (
            HistGradientBoostingClassifier(
                l2_regularization=1.0, class_weight="balanced", random_state=RANDOM_STATE),
            {"learning_rate": [0.02, 0.05], "max_iter": [100, 200], "max_leaf_nodes": [4, 15]},
        ),
        "knn": (
            KNeighborsClassifier(),
            {"n_neighbors": [5, 11, 21, 41], "weights": ["uniform", "distance"]},
        ),
    }
    return {
        name: (
            Pipeline([("prep", preprocessor(key)), ("model", model)]),
            {f"model__{setting}": values for setting, values in grid.items()},
        )
        for name, (model, grid) in models.items()
    }


def compare_candidates(key, X_train, y_train):
    """Tune every candidate on the training data only. Returns (name -> result)."""
    folds = StratifiedKFold(n_splits=CV_FOLDS, shuffle=True, random_state=RANDOM_STATE)
    results = {}
    for name, (pipeline, grid) in candidates(key).items():
        search = GridSearchCV(
            pipeline, grid, cv=folds, n_jobs=-1, refit=False,
            scoring={"roc_auc": "roc_auc", "accuracy": "accuracy",
                     "balanced_accuracy": "balanced_accuracy"})
        search.fit(X_train, y_train)
        cv = search.cv_results_
        best = int(np.argmax(cv["mean_test_roc_auc"]))
        results[name] = {
            "mean": round(float(cv["mean_test_roc_auc"][best]), 3),
            "std": round(float(cv["std_test_roc_auc"][best]), 3),
            "accuracy": round(float(cv["mean_test_accuracy"][best]), 3),
            "balancedAccuracy": round(float(cv["mean_test_balanced_accuracy"][best]), 3),
            "settings": {k.removeprefix("model__"): v for k, v in cv["params"][best].items()},
        }
    return results


def choose_model(results):
    """Pick the winner from compare_candidates' results.

    Differences in ROC-AUC smaller than one standard error of the best score are
    noise, so those models count as tied and the simplest of them wins. Plain
    accuracy is deliberately not the yardstick: a model that calls almost nobody
    at risk of stroke scores 95% on this data and catches no one.
    """
    best = max(results.values(), key=lambda result: result["mean"])
    cutoff = best["mean"] - best["std"] / math.sqrt(CV_FOLDS)
    return next(name for name, result in results.items() if result["mean"] >= cutoff)


def fit_model(key, name, settings, X, y):
    """Fit the named candidate with its tuned settings, ready for predict_proba."""
    pipeline, _ = candidates(key)[name]
    pipeline.set_params(**{f"model__{setting}": value for setting, value in settings.items()})
    if name != "svm":
        return pipeline.fit(X, y)
    # An SVM gives a distance from its boundary, not a probability, so a sigmoid is
    # fitted on top. Sample weights replace class_weight so that the sigmoid is
    # balanced too and the score means the same as every other model's.
    svm = pipeline.named_steps["model"].set_params(class_weight=None)
    pipeline.steps[-1] = ("model", CalibratedClassifierCV(svm, ensemble=False))
    return pipeline.fit(X, y, model__sample_weight=compute_sample_weight("balanced", y))


def evaluate(model, X_test, y_test):
    probability = model.predict_proba(X_test)[:, 1]
    predicted = (probability >= 0.5).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_test, predicted, labels=[0, 1]).ravel()
    return {
        "rocAuc": round(float(roc_auc_score(y_test, probability)), 3),
        "accuracy": round(float(accuracy_score(y_test, predicted)), 3),
        "sensitivity": round(float(recall_score(y_test, predicted, zero_division=0)), 3),
        "specificity": round(float(tn / (tn + fp)) if (tn + fp) else 0.0, 3),
        "precision": round(float(precision_score(y_test, predicted, zero_division=0)), 3),
        "f1": round(float(f1_score(y_test, predicted, zero_division=0)), 3),
        "confusionMatrix": {"tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp)},
    }


def train_one(key):
    spec = DISEASES[key]
    X, y = spec["loader"]()
    X = X[feature_columns(key)]

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, stratify=y, random_state=RANDOM_STATE)

    cv_scores = compare_candidates(key, X_train, y_train)
    best = choose_model(cv_scores)
    settings = cv_scores[best]["settings"]

    held_out = fit_model(key, best, settings, X_train, y_train)
    test_metrics = evaluate(held_out, X_test, y_test)

    final = fit_model(key, best, settings, X, y)
    joblib.dump({"key": key, "model": final, "columns": feature_columns(key)},
                MODEL_DIR / f"{key}.joblib")

    return {
        "name": spec["name"],
        "dataset": spec["dataset"],
        "rows": int(len(X)),
        "positiveRate": round(float(y.mean()), 3),
        "trainRows": int(len(X_train)),
        "testRows": int(len(X_test)),
        "selectedModel": best,
        "selectedSettings": settings,
        "crossValidationRocAuc": cv_scores,
        "testSet": test_metrics,
        "features": [feature["name"] for feature in spec["features"]],
    }


def train_all(verbose=True):
    MODEL_DIR.mkdir(exist_ok=True)
    started = time.time()
    report = {
        "trainedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "sklearnVersion": sklearn.__version__,
        "randomState": RANDOM_STATE,
        "models": {},
    }
    for key in DISEASES:
        if verbose:
            print(f"training {key} ...", flush=True)
        report["models"][key] = train_one(key)
        if verbose:
            m = report["models"][key]
            print(f"  {m['selectedModel']:20s} test ROC-AUC {m['testSet']['rocAuc']:.3f}  "
                  f"accuracy {m['testSet']['accuracy']:.3f}", flush=True)
    report["trainingSeconds"] = round(time.time() - started, 1)
    (MODEL_DIR / "metrics.json").write_text(json.dumps(report, indent=2))
    if verbose:
        print(f"done in {report['trainingSeconds']}s -> {MODEL_DIR}")
    return report


if __name__ == "__main__":
    train_all()
