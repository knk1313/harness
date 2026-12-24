# Feasibility

Read this when the question is whether a technology, library, model, or API can do the job well enough.

## Before building

- Look for the limit in the official documentation first: supported versions, size and rate limits, price, license. Many questions end here
- Find the part most likely to fail and test only that. Setting up the easy parts first uses up the time and proves nothing
- Set the bar as a number with its condition: "within 300 ms for a 10-page PDF on this machine", "right for 18 of 20 samples". Take it from what the product needs, not from what looks reachable
- Decide what to compare against: the current way, or the simplest alternative. Without one, a number has no meaning

## Input decides the answer

- Use real input, or input as awkward as the real one: the longest, the broken, the badly scanned, the Japanese text with mixed widths. A demo sample always works
- Pick the samples before looking at any result, and do not drop the ones that fail

## Measuring

- Speed: warm up once, then measure at least ten times, and report the median and the slowest. Separate the first run from the rest
- Quality of an AI model's output: fix a set of 10 to 30 samples with the expected answer, run each several times because the output varies, and count. Show the failures themselves. Do not tune the prompt on the same samples you report
- Cost: measure the usage per item, and multiply by the expected number per month
- Write down the versions, the model name, the machine, and the settings. A number that cannot be measured again does not support a decision

## Reading the result

- "It worked once" means only that it is not impossible
- When it misses the bar, say by how much, and whether the cause is the approach or something that can be improved. Do not start optimizing inside the prototype; that is the next question
- Say what a pass does not cover: load, long running, other machines, future versions
