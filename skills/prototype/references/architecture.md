# Architecture

Read this when the question is whether a set of parts works together: services, queues, databases, processes on a device, or several AI agents.

## Decide what to prove

Write the design as one claim that could be false: "when the worker stops halfway, no job is lost or done twice". Take it from the quality that matters most here: speed under load, surviving a failure, consistency, cost, ease of changing a part, or security.

Before building, draw the parts and the arrows between them, and mark the arrow you trust least. That is where to build first.

## Two ways to build

| Way | When | What happens to the code |
| --- | --- | --- |
| Experiment | The design may be wrong, or two designs compete | Thrown away |
| Walking skeleton | The design is mostly settled, and the doubt is whether the parts connect | Kept, so it needs production quality from the first line. It is not a prototype: hand it to `design-handoff` |

Say which one it is. An experiment that quietly becomes the product is the most expensive result.

## Build

- Connect the real parts end to end, with the thinnest content in each: one kind of request, one table, one message. Do not mock the arrow in question; the behavior of the real database, queue, or OS is the thing being tested
- Run everything locally in containers or processes when that is close enough. When the answer depends on the cloud service itself (cold start, limits, network delay), use the smallest real one after telling the user the cost, and delete it at the end
- To compare two designs, keep the same request, data, and load for both, and change one thing

## Try to break it

Passing the ordinary path proves little. Force the case behind the claim:

- Load: the expected peak, then ten times that, with a realistic amount of data already stored. Record the slowest requests, not only the average, and what ran out first
- Failure: stop one part in the middle of the work, make another slow, deliver the same message twice, fill the disk or the queue. Then check what was lost, doubled, or left stuck, and how it recovers
- Change: make one change that is likely in the next months, and count the parts it touches
- Sight: when something failed above, could the cause be found from the logs?

Test only a local environment, or one made for this. Never put load or failures on production or on someone else's service.

## Report

Besides the usual report, give the diagram, the measured numbers with their conditions, and the decision this supports: adopt, adopt with a change, or reject, with the alternative that was not taken and why. Tell apart what was measured and what is only expected.
