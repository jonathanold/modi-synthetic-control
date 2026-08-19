# What you compare is what you get

Replication code for the post [*What you compare is what you get: Did Modi cost Indians \$1,000 a
year?*](https://jonathanold.github.io/posts/what-you-compare-is-what-you-get/), which re-examines the
growth results in Grier and Grier (2026), *Promises, Promises: Governance and Growth in India under
Modi*.

The paper estimates the effect of the 2014 change of government on Indian income per head with a
synthetic control: India is compared to a weighted average of fourteen candidate countries, chosen so
that the average tracks India before 2014. By 2023 India sits about \$1,000 below that average, and
the paper reads the gap as the cost of the Modi government.

This repository rebuilds that estimate from the raw Penn World Table and then changes one design
choice at a time. Three changes each reverse the sign of the estimated effect:

| Specification | India minus its synthetic twin, 2023 |
| --- | ---: |
| The paper's, rebuilt from raw PWT 11.0 | −\$996 |
| Candidate countries: every country with 20m+ people (53) | +\$39 |
| Candidate countries: every country with complete data (129) | +\$641 |
| Outcome: growth rates rather than income levels | +\$309 |
| Income series: GDP at constant national prices | +\$471 |

Two placebo tests give the design a Modi-sized effect where there is nothing to find: moving the
treatment date to 2008 opens a −\$446 gap by 2013, still before Modi took office, and Pakistan
treated in 2014 ends 2023 −\$1,313 below its own synthetic twin, a larger shortfall in percentage
terms than India's.

## Quick start

```stata
* edit the path on line 38, then:
do code/00_master.do
```

then, for the figures:

```bash
python code/05_figures.py
```

The master file downloads the data, so the first run needs a network connection. Everything else is
self-contained.

## Requirements

Stata 14 or later and the `synth` package (Abadie, Diamond and Hainmueller), which `00_master.do`
installs from SSC if it is missing. No other user-written commands are used.

The figures are drawn in Python rather than Stata, because the post's figures are, and shipping the
script that drew them is the only way this repository can produce the figures the post shows rather
than lookalikes. It needs `pandas` and `matplotlib` and nothing else.

Runtime is a few hours on a laptop, almost all of it in the two 129-country runs: `synth` with the
`nested` option optimises over the full predictor-weight matrix, and that cost grows quickly in the
number of donor countries. Files 04 and 05 read what 03 saved, so the numbers and the figures can be
redrawn in seconds once the estimation has finished.

## Data

Both files are downloaded by `01_getdata.do` and are not committed here.

- **Penn World Table 11.0** — Feenstra, Inklaar and Timmer (2015), *American Economic Review* 105(10),
  3150–3182. Downloaded from DataverseNL, [doi:10.34894/FABVLR](https://doi.org/10.34894/FABVLR).
- **The authors' own income panel** — `data/income_panel.dta` from their replication package,
  [github.com/rgrier88/modi-promises-replication](https://github.com/rgrier88/modi-promises-replication).
  It is used twice: to check that the rebuild from raw PWT reproduces their data, and to reproduce the
  number their own package produces.

`02_build.do` will not proceed unless the rebuilt series match theirs. The authors ship one income
variable, `rgdppc`, without saying which PWT series it is; the gate confirms that it is `rgdpe/pop`
(expenditure-side real GDP at chained PPPs) to within float precision, and that the four predictors
agree exactly. Every claim in the post that begins "re-running the authors' specification" rests on
that check.

## What each file does

| File | |
| --- | --- |
| `00_master.do` | paths, package install, runs everything below |
| `01_getdata.do` | downloads PWT 11.0 and the authors' panel |
| `02_build.do` | validation gate, then the three donor pools and the growth panel |
| `03_estimate.do` | all thirteen synthetic controls the post reports |
| `04_numbers.do` | every number the post states, checked against the post |
| `05_figures.py` | the six figures, exactly as they appear in the post |

Figures are written to `output/figures/`, `synth`'s gap files to `output/gaps/`, and the full Stata
log to `output/logs/`.

`04_numbers.do` prints every quantity the post states next to the value the post prints, and ends with
either "every number in the post reproduces" or a list of mismatches:

```
  2023 gap, India minus Frankenstein India (USD)             -996   post:  -996   OK
     as a share of India's 2023 income (%)                  -11.0   post: -11.0   OK
  pre-treatment RMSPE (USD)                                  59.8
  recipe: ETH 42%, CHN 28%, BGD 21%, PHL 5%, PAK 4%
```

It reads only what `03_estimate.do` saved, so it runs in under a minute on its own.

## The specification

Every run uses the authors' command, from `income_results.do` in their package:

```stata
synth rgdppc rgdppc(1986) rgdppc(1991) rgdppc(1996)
      rgdppc(2001) rgdppc(2006) rgdppc(2011)
      csh_g hc csh_x csh_i,
      trunit(`tr') trperiod(2014) nested
```

Three details of it carry the replication, and `03_estimate.do` reproduces all three exactly: six lags
of the outcome at five-year spacing; four covariates listed *without* a year argument, which makes
`synth` average them over the whole 1984–2013 pre-treatment window rather than read them in any single
year; and `nested`, the full outer optimisation over the predictor-weight matrix, which gives
materially different weights from `synth`'s faster default. Runs that change the donor pool, the
outcome, the income series or the treatment date change that one element and nothing else.

One number in the post is a pure artefact of the authors' file format rather than of their design.
Their shipped panel stores income in Stata `float`, about seven significant digits. Estimating on the
identical data at full precision moves the 2023 gap from −\$807 to −\$996: rounding in the seventh
digit swaps Egypt out of the recipe and the Philippines in, and moves the headline result by \$189.
`03_estimate.do` runs the rebuild both ways to isolate that.

## Citation

Grier, Kevin and Robin Grier (2026), "Promises, Promises: Governance and Growth in India under Modi".
Replication package: [github.com/rgrier88/modi-promises-replication](https://github.com/rgrier88/modi-promises-replication).

Abadie, Alberto, Alexis Diamond and Jens Hainmueller (2010), "Synthetic Control Methods for
Comparative Case Studies", *Journal of the American Statistical Association* 105(490), 493–505.
