# Fire-alarm-system-monitoring-contract

Life safety platform coordinating monitoring services, verifying signal transmission, and ensuring emergency response.

## Overview
This repository contains a Clarinet project with a Clarity smart contract that:
- Registers monitored fire-alarm systems and their owners
- Tracks signal transmission heartbeats and test results
- Manages monitoring subscriptions and emergency contacts
- Provides emergency notification and escalation primitives

## Tech
- Clarity (Stacks) via Clarinet
- No cross-contract calls; single-contract, self-contained design

## Getting started
- Install Clarinet: https://docs.hiro.so/clarinet/
- Check contracts: `clarinet check`
- Run tests: `npm test` (scaffolded)

## Branching model
- main: initialization + docs only
- development: contracts and changes
