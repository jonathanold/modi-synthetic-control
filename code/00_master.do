********************************************************************************
* 00_master.do
*
* Replication code for "What you compare is what you get: Did Modi cost Indians
* $1,000 a year?", a critique of the growth results in Grier and Grier (2026),
* "Promises, Promises: Governance and Growth in India under Modi".
*
* Post:  https://jonathanold.github.io/posts/what-you-compare-is-what-you-get/
*
* HOW TO RUN
*   1. Set the global `root' below to wherever you cloned this repository.
*   2. Run this file.  It downloads the data, so it needs a network connection
*      the first time.
*
* REQUIREMENTS
*   Stata 14 or later, and the -synth- package (installed automatically below).
*   The figures are drawn in Python (pandas and matplotlib) rather than Stata,
*   because the post's figures are; see 05_figures.py.
*   Total runtime is a few hours on a laptop.  Almost all of it is the two
*   129-country runs: -synth- with the `nested' option optimises over the full
*   predictor-weight matrix, and that cost grows quickly in the number of donors.
*
* WHAT EACH FILE DOES
*   01_getdata.do    downloads Penn World Table 11.0 and the authors' own panel
*   02_build.do      checks the authors' panel against raw PWT, then builds the
*                    three donor pools and the growth-rate panel
*   03_estimate.do   every synthetic control the post reports (thirteen of them)
*   04_numbers.do    every number the post states, printed next to the value
*                    the post prints
*   05_figures.py    the six figures, exactly as they appear in the post.  Not
*                    run from here; after this file finishes, run
*                        python code/05_figures.py
*
* 04 and 05 only read what 03 saved, so either can be re-run on its own in under
* a minute once the estimation has finished.
********************************************************************************

clear all
set more off
set max_memory 8g

* ---------------------------------------------------------------- EDIT THIS --
global root "/Users/jonathanold/Documents/GitHub/modi-synthetic-control"
* -----------------------------------------------------------------------------

global code    "$root/code"
global raw     "$root/data/raw"
global data    "$root/data"
global gaps    "$root/output/gaps"
global figures "$root/output/figures"
global logs    "$root/output/logs"

capture mkdir "$root/data"
capture mkdir "$raw"
capture mkdir "$root/output"
capture mkdir "$gaps"
capture mkdir "$figures"
capture mkdir "$logs"

capture which synth
if _rc {
    ssc install synth, replace
}

capture log close _all
log using "$logs/master.log", replace text

do "$code/01_getdata.do"
do "$code/02_build.do"
do "$code/03_estimate.do"
do "$code/04_numbers.do"

display as result _n "00_master.do complete"
display as text    "next, for the figures:  python code/05_figures.py"
log close
