# Logic

Read this when the question is whether states, rules, or a data shape hold up. These look right on paper and break in the third awkward case.

## Build

- Write the rules as a small pure module: state and action in, new state out. No screen code, clock, network, or storage inside. This part may survive the prototype
- Around it, put the thinnest way to press actions and see the whole state. For people who do not read code, one HTML file that opens with a double click, with labels in the words of the domain. For the developer alone, a terminal program is enough
- Show the full state after every action, and mark what changed. Also show the actions that are not allowed now, and why

## Try the cases

Prepare the cases as buttons or a script that always starts from the same state:

1. The ordinary path
2. The same action twice, and actions in the wrong order
3. Someone acting on an old screen: hold a copy of the state, change the real one, then act on the copy. This shows whether the rules notice. It does not test two writes at the same moment; that is Architecture
4. Stopping in the middle and coming back later
5. Undoing, cancelling, or deleting something that others refer to
6. The case that made the user doubt the design

For a data shape, write down the questions the product has to answer ("who had it on that day?"), and check that each can be answered from the data alone.

When there are many states, also run random sequences of actions, and check after each one that what must always be true still is. Report the shortest sequence that breaks it.

## What to look for

Build only the states the user named. When one seems to be missing (in progress, failed, taken back), do not add it; list it as a rule to decide.

The useful moment is "that should not be possible", or "I thought it would do the other thing". Each one is a flaw in the idea, not in the prototype. List them with the sequence that led there, and the rule that has to be decided.
