import { Cl } from "@stacks/transactions";
import { beforeEach, describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const deployer = accounts.get("deployer")!;

describe("Community Rewards System - Basic Tests", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
  });

  it("should register a new user", () => {
    const response = simnet.callPublicFn(
      "community-rewards",
      "register-user",
      [],
      address1
    );

    expect(response.result).toBeOk(Cl.stringAscii("User registered successfully"));
  });

  it("should record activity and award points", () => {
    // First register the user
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    
    // Then record activity
    const response = simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [
        Cl.uint(1000), // water collected (1000L)
        Cl.uint(5),    // participation score
        Cl.uint(8)     // reporting accuracy
      ],
      address1
    );

    expect(response.result).toBeOk();
  });

  it("should prevent duplicate activity recording", () => {
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    
    // Record first activity
    simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(500), Cl.uint(3), Cl.uint(7)],
      address1
    );

    // Try to record again on same day
    const response = simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(300), Cl.uint(2), Cl.uint(5)],
      address1
    );

    expect(response.result).toBeErr(Cl.uint(105)); // ERR_ALREADY_CLAIMED
  });

  it("should allow users to claim rewards", () => {
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    
    // Record some activity first
    simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(1000), Cl.uint(5), Cl.uint(8)],
      address1
    );

    // Then claim rewards
    const response = simnet.callPublicFn(
      "community-rewards",
      "claim-rewards",
      [],
      address1
    );

    expect(response.result).toBeOk();
  });

  it("should fail for unregistered user activity", () => {
    const response = simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(500), Cl.uint(3), Cl.uint(5)],
      address2 // unregistered user
    );

    expect(response.result).toBeErr(Cl.uint(101)); // ERR_USER_NOT_FOUND
  });

  it("should allow reward transfers between users", () => {
    // Register both users
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    simnet.callPublicFn("community-rewards", "register-user", [], address2);
    
    // Give address1 some rewards
    simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(2000), Cl.uint(10), Cl.uint(10)],
      address1
    );

    // Transfer rewards
    const response = simnet.callPublicFn(
      "community-rewards",
      "transfer-rewards",
      [Cl.principal(address2), Cl.uint(25)],
      address1
    );

    expect(response.result).toBeOk(Cl.stringAscii("Transfer successful"));
  });

  it("should allow contract owner to update multiplier", () => {
    const response = simnet.callPublicFn(
      "community-rewards",
      "update-reward-multiplier",
      [Cl.uint(150)],
      deployer
    );

    expect(response.result).toBeOk(Cl.stringAscii("Multiplier updated"));
  });

  it("should prevent non-owner from updating multiplier", () => {
    const response = simnet.callPublicFn(
      "community-rewards",
      "update-reward-multiplier",
      [Cl.uint(150)],
      address1
    );

    expect(response.result).toBeErr(Cl.uint(100)); // ERR_UNAUTHORIZED
  });

  it("should handle zero activity inputs", () => {
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    
    const response = simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(0), Cl.uint(0), Cl.uint(0)],
      address1
    );

    expect(response.result).toBeOk();
  });

  it("should handle large activity values", () => {
    simnet.callPublicFn("community-rewards", "register-user", [], address1);
    
    const response = simnet.callPublicFn(
      "community-rewards",
      "record-activity",
      [Cl.uint(10000), Cl.uint(50), Cl.uint(20)],
      address1
    );

    expect(response.result).toBeOk();
  });
});