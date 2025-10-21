import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;

const contractName = "Time-Tracking-for-Remote-Workers";

describe("Analytics Feature Tests", () => {
  it("ensures simnet is initialized", () => {
    expect(simnet.blockHeight).toBeDefined();
  });

  it("should allow adding workers and creating projects", () => {
    // Add worker
    const workerResult = simnet.callPublicFn(
      contractName,
      "add-worker", 
      [Cl.principal(address1), Cl.uint(50000000)],
      deployer
    );
    expect(workerResult.result).toBeOk();

    // Create project
    const projectResult = simnet.callPublicFn(
      contractName,
      "create-project",
      [Cl.stringAscii("Test Project"), Cl.stringAscii("Test Client")],
      deployer  
    );
    expect(projectResult.result).toBeOk();
  });

  it("should generate productivity report for valid worker", () => {
    // Add worker first
    simnet.callPublicFn(
      contractName,
      "add-worker",
      [Cl.principal(address1), Cl.uint(50000000)], 
      deployer
    );

    // Test productivity report
    const result = simnet.callReadOnlyFn(
      contractName,
      "generate-productivity-report",
      [Cl.principal(address1), Cl.uint(0), Cl.uint(1000)],
      address1
    );
    expect(result.result).toBeOk();
  });

  it("should fail productivity report for non-existent worker", () => {
    const result = simnet.callReadOnlyFn(
      contractName,
      "generate-productivity-report", 
      [Cl.principal(address2), Cl.uint(0), Cl.uint(1000)],
      address2
    );
    expect(result.result).toBeErr();
  });

  it("should calculate project time distribution", () => {
    // Create project first
    simnet.callPublicFn(
      contractName,
      "create-project",
      [Cl.stringAscii("Analytics Project"), Cl.stringAscii("Analytics Client")],
      deployer
    );

    const result = simnet.callReadOnlyFn(
      contractName,
      "calculate-project-time-distribution",
      [Cl.uint(1), Cl.uint(500)], // Smaller billing period to avoid underflow
      deployer
    );
    expect(result.result).toBeOk();
  });

  it("should export session summary", () => {
    // Add worker first
    simnet.callPublicFn(
      contractName,
      "add-worker",
      [Cl.principal(address1), Cl.uint(60000000)],
      deployer
    );

    const result = simnet.callReadOnlyFn(
      contractName,
      "export-session-summary",
      [Cl.principal(address1), Cl.uint(5)], // Small limit
      address1
    );
    expect(result.result).toBeOk();
  });

  it("should calculate billing period totals", () => {
    const result = simnet.callReadOnlyFn(
      contractName,
      "calculate-billing-period-totals",
      [Cl.uint(1), Cl.uint(100)], // Simple range 
      deployer
    );
    expect(result.result).toBeOk();
  });

  it("should get worker allocation insights", () => {
    // Add worker first
    simnet.callPublicFn(
      contractName,
      "add-worker",
      [Cl.principal(address1), Cl.uint(55000000)],
      deployer
    );

    const result = simnet.callReadOnlyFn(
      contractName,
      "get-worker-allocation-insights", 
      [Cl.principal(address1)],
      address1
    );
    expect(result.result).toBeOk();
  });

  it("should handle complete workflow", () => {
    // Setup
    const workerResult = simnet.callPublicFn(
      contractName,
      "add-worker",
      [Cl.principal(address1), Cl.uint(70000000)],
      deployer
    );
    expect(workerResult.result).toBeOk();

    const projectResult = simnet.callPublicFn(
      contractName, 
      "create-project",
      [Cl.stringAscii("Workflow Test"), Cl.stringAscii("Test Company")],
      deployer
    );
    expect(projectResult.result).toBeOk();

    // Clock in
    const clockIn = simnet.callPublicFn(
      contractName,
      "clock-in",
      [Cl.uint(1)],
      address1
    );
    expect(clockIn.result).toBeOk();

    // Mine some blocks
    simnet.mineEmptyBlocks(25);

    // Clock out
    const clockOut = simnet.callPublicFn(
      contractName,
      "clock-out",
      [Cl.stringAscii("Test work completed")],
      address1
    );
    expect(clockOut.result).toBeOk();

    // Test analytics with real data
    const analytics = simnet.callReadOnlyFn(
      contractName,
      "generate-productivity-report",
      [Cl.principal(address1), Cl.uint(0), Cl.uint(500)],
      address1
    );
    expect(analytics.result).toBeOk();
  });
});
