import { createViewSDK } from "@salesforce/platform-sdk/view";

let viewSDK: ReturnType<typeof createViewSDK> | undefined;

export function getViewSDK() {
  return viewSDK ??= createViewSDK();
}
