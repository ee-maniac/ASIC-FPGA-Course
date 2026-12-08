# Digital System Design (ASIC & FPGA)

**University:** Sharif University of Technology (SUT)    
**Department:** Electrical Engineering  

## Overview
This repository contains my homework assignments, RTL/SystemVerilog designs, post-synthesis simulations, and course project for the **Digital System Design** course at Sharif University of Technology. Each directory includes the original assignment specification, source/simulation files, and selected report deliverables.

### Core Topics Covered
- Structural vs. RTL Modeling & Bidirectional Bus Interfaces
- Blocking vs. Non-Blocking Assignments & Simulation-Synthesis Mismatches
- Parameterized Hardware Generation (`generate`, Functions & Automated Testbench Tasks)
- Multi-Block Moore Finite State Machines & Signed Arithmetic in SystemVerilog
- Sequential Timing Analysis (Setup/Hold Constraints, Clock Skew & Slack Calculation)
- Clock Domain Crossing (CDC), Metastability Resolution & Post-Synthesis SDF Simulation
- End-to-End ASIC/FPGA Module Design, Logic Synthesis & Gate-Level Verification

---

## Repository Structure

Each coursework folder follows a standardized three-part layout:
- `assignment/` — Original problem statements and Design Requirement Specifications (DRS).
- `src/` — Verilog/SystemVerilog RTL modules, testbenches, synthesis scripts, and golden models.
- `report/` — Selected reports, timing/CDC analyses, waveform logs, and final project documentation.

| Deliverable | Topic | Directory |
| :--- | :--- | :--- |
| **Homework 1** | 4-Register File with Bidirectional Data Bus (Structural vs. RTL) | [`./HW1`](./HW1) |
| **Homework 2** | 4-Bit Up/Down Counter, 7-Segment Decoder & Blocking/Non-Blocking Bugs | [`./HW2`](./HW2) |
| **Homework 3** | Parameterized Fibonacci LFSR (`generate`, Functions & Verification Tasks) | [`./HW3`](./HW3) |
| **Homework 4** | 3-Block Moore FSM Serial Transceiver (`typedef enum` & Signed Comparison) | [`./HW4`](./HW4) |
| **Homework 5** | Sequential Circuit Timing Analysis, Clock Skew & Slack Closure | [`./HW5`](./HW5) |
| **Homework 6** | Metastability, 2-Flop CDC Synchronizers & Post-Synthesis SDF Simulation | [`./HW6`](./HW6) |
| **Course Project** | Dual-RO Temperature Engine (DRS Implementation & Gate-Level Verification) | [`./Project`](./Project) |

---

## Tools & Simulation Environment
- **HDL:** Verilog, SystemVerilog
- **Simulation:** Digital CAD tools
- **Synthesis & Verification:** Digital CAD tools
