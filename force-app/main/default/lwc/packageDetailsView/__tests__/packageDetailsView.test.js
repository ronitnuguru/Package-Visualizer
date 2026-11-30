import { createElement } from "@lwc/engine-dom";
import PackageDetailsView from "c/packageDetailsView";
import getPackageVersionBySubscriberId from "@salesforce/apex/PackageVisualizerCtrl.getPackageVersionBySubscriberId";

import getRecommendationEligibility from "@salesforce/apexContinuation/PackageVisualizerCtrl.getRecommendationEligibility";
import get2GPPackageVersionList from "@salesforce/apexContinuation/PackageVisualizerCtrl.get2GPPackageVersionList";
import setPackage2Fields from "@salesforce/apexContinuation/PackageVisualizerCtrl.setPackage2Fields";

jest.mock(
  "@salesforce/apex/PackageVisualizerCtrl.getPackageVersionBySubscriberId",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apexContinuation/PackageVisualizerCtrl.get2GPPackageVersionList",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apexContinuation/PackageVisualizerCtrl.setPackage2Fields",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apexContinuation/PackageVisualizerCtrl.getRecommendationEligibility",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

// The bundled datatable stub predates the disabled-rows property.
jest.mock("lightning/datatable", () => {
  const { registerDecorators } = require("@lwc/engine-dom");
  const { default: Datatable } = jest.requireActual("lightning/datatable");
  class DatatableWithDisabledRows extends Datatable {}
  registerDecorators(DatatableWithDisabledRows, {
    publicProps: { disabledRows: { config: 0 } }
  });
  return { __esModule: true, default: DatatableWithDisabledRows };
});

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

describe("c-package-details-view", () => {
  beforeEach(() => {
    getRecommendationEligibility.mockResolvedValue({
      currentVersionId: null,
      eligibleVersionIds: []
    });
  });

  afterEach(() => {
    while (document.body.firstChild)
      document.body.removeChild(document.body.firstChild);
    jest.clearAllMocks();
  });

  it("shows the recommendation illustration when the empty section is expanded", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    document.body.appendChild(element);

    element.shadowRoot.querySelector(".slds-section__title-action").click();
    await flushPromises();

    const emptyState = element.shadowRoot.querySelector(
      "lightning-empty-state"
    );
    expect(emptyState.textContent).toContain(
      "doesn’t have a recommended version yet"
    );
    expect(getPackageVersionBySubscriberId).not.toHaveBeenCalled();
  });

  it.each(["Unlocked", "Locked", undefined])(
    "hides the recommendation section for package type %s in view and edit modes",
    async (packageType) => {
      const element = createElement("c-package-details-view", {
        is: PackageDetailsView
      });
      element.id = "0Ho000000000001";
      element.packageType = packageType;
      document.body.appendChild(element);

      expect(
        element.shadowRoot.querySelector(".slds-section__title-action")
      ).toBeNull();
      element.editMode = true;
      await flushPromises();
      expect(
        element.shadowRoot.querySelector(".slds-section__title-action")
      ).toBeNull();
      expect(get2GPPackageVersionList).not.toHaveBeenCalled();
      expect(getRecommendationEligibility).not.toHaveBeenCalled();
    }
  );

  it("shows converted package only when present and places distribution above creator", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    document.body.appendChild(element);
    let inputs = [...element.shadowRoot.querySelectorAll("lightning-input")];
    expect(
      inputs.find((input) => input.label === "Converted From Package ID")
    ).toBeUndefined();
    expect(
      inputs.findIndex((input) => input.label === "Distribution Type")
    ).toBeLessThan(inputs.findIndex((input) => input.label === "Created By"));
    expect(
      element.shadowRoot.querySelector(".slds-section__title-action")
    ).not.toBeNull();
    element.convertedFromPackageId = "033000000000001";
    await flushPromises();
    inputs = [...element.shadowRoot.querySelectorAll("lightning-input")];
    expect(
      inputs.find((input) => input.label === "Converted From Package ID").value
    ).toBe("033000000000001");
  });

  it("loads recommended version on expansion and clears it when the ID changes", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    element.recommendedVersionId = "04t000000000001";
    getPackageVersionBySubscriberId.mockResolvedValue({
      id: "05i000000000001",
      versionNumber: "1.0.0-1",
      subscriberPackageVersionId: element.recommendedVersionId
    });
    document.body.appendChild(element);
    const button = element.shadowRoot.querySelector(
      ".slds-section__title-action"
    );
    expect(button.getAttribute("aria-expanded")).toBe("false");
    button.click();
    await flushPromises();
    expect(getPackageVersionBySubscriberId).toHaveBeenCalledWith({
      subscriberPackageVersionId: "04t000000000001"
    });
    expect(
      element.shadowRoot.querySelector("c-package-version-details")
        .packageVersionNumber
    ).toBe("1.0.0-1");
    element.recommendedVersionId = "04t000000000002";
    await flushPromises();
    expect(
      element.shadowRoot.querySelector("c-package-version-details")
    ).toBeNull();
    expect(
      element.shadowRoot
        .querySelector(".slds-section__title-action")
        .getAttribute("aria-expanded")
    ).toBe("false");
  });

  it("shows an error when the recommended version is unavailable", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    element.recommendedVersionId = "04t000000000001";
    getPackageVersionBySubscriberId.mockResolvedValue(null);
    document.body.appendChild(element);
    element.shadowRoot.querySelector(".slds-section__title-action").click();
    await flushPromises();
    expect(
      element.shadowRoot.querySelector('[role="status"]').textContent
    ).toContain("Unable to load");
  });
  it("keeps the selection across pages and saves it with other Details edits", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    document.body.appendChild(element);

    const firstPage = Array.from({ length: 50 }, (_, index) => ({
      id: `05i${String(index).padStart(12, "0")}`,
      subscriberPackageVersionId: `04t${String(index).padStart(12, "0")}`,
      versionNumber: `2.0.${50 - index}-1`
    }));
    const selected = firstPage[0];
    get2GPPackageVersionList
      .mockResolvedValueOnce(firstPage)
      .mockResolvedValueOnce([
        { id: "05i000000000050", subscriberPackageVersionId: "04t000000000050" }
      ]);
    setPackage2Fields.mockResolvedValue("success");
    const onUpdate = jest.fn();
    element.addEventListener("fieldupdate", onUpdate);

    element.editMode = true;
    await flushPromises();
    const section = element.shadowRoot.querySelector(".slds-section__content");
    const table = section.querySelector("lightning-datatable");
    const saveButtons = [
      ...element.shadowRoot.querySelectorAll("lightning-button")
    ].filter((button) => button.label === "Save");
    expect(saveButtons).toHaveLength(1);
    expect(section.querySelector("lightning-button")).toBeNull();
    expect(saveButtons[0].disabled).toBe(false);
    expect(table.maxRowSelection).toBe("1");
    expect(table.data).toHaveLength(50);
    expect(table.enableInfiniteLoading).toBe(true);
    expect(
      table.parentElement.classList.contains("recommended-versions-scroll")
    ).toBe(true);
    expect(get2GPPackageVersionList).toHaveBeenNthCalledWith(
      1,
      expect.objectContaining({
        sortedBy: "createdDate",
        sortDirection: "desc",
        versionLimit: "50",
        versionOffset: "0",
        filterWrapper: expect.arrayContaining([
          expect.objectContaining({ fieldName: "IsReleased", value: "true" })
        ])
      })
    );

    table.dispatchEvent(
      new CustomEvent("rowselection", { detail: { selectedRows: [selected] } })
    );
    table.dispatchEvent(new CustomEvent("loadmore"));
    await flushPromises();
    expect(table.data).toHaveLength(51);
    expect(table.enableInfiniteLoading).toBe(false);
    expect(getRecommendationEligibility).toHaveBeenCalledTimes(1);
    expect(table.selectedRows).toEqual([selected.subscriberPackageVersionId]);
    expect(setPackage2Fields).not.toHaveBeenCalled();

    [...element.shadowRoot.querySelectorAll("lightning-input.edit-field")].find(
      (input) => input.name === "Name"
    ).value = "Updated package";
    saveButtons[0].click();
    await flushPromises();
    expect(setPackage2Fields).toHaveBeenCalledTimes(1);
    expect(setPackage2Fields).toHaveBeenCalledWith({
      filterWrapper: expect.arrayContaining([
        { fieldName: "Name", value: "Updated package", dataType: "STRING" },
        {
          fieldName: "RecommendedVersionId",
          value: selected.subscriberPackageVersionId,
          dataType: "STRING"
        }
      ]),
      objectName: "Package2",
      objectId: element.id
    });
    expect(onUpdate).toHaveBeenCalledTimes(1);
    expect(element.recommendedVersionId).toBe(
      selected.subscriberPackageVersionId
    );
    expect(section.querySelector("lightning-datatable")).toBeNull();
    expect(
      section.querySelector("c-package-version-details").packageVersionNumber
    ).toBe(selected.versionNumber);
  });
  it("discards a selected recommendation on Cancel and can save Details without a selection", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.name = "Current package";
    element.packageType = "Managed";
    const version = {
      subscriberPackageVersionId: "04t000000000001",
      versionNumber: "1.0.0-1"
    };
    get2GPPackageVersionList.mockResolvedValue([version]);
    setPackage2Fields.mockResolvedValue("success");
    document.body.appendChild(element);

    element.editMode = true;
    await flushPromises();
    element.shadowRoot
      .querySelector("lightning-datatable")
      .dispatchEvent(
        new CustomEvent("rowselection", { detail: { selectedRows: [version] } })
      );
    element.shadowRoot
      .querySelector('lightning-button[title="Cancel"]')
      .click();
    await flushPromises();
    expect(setPackage2Fields).not.toHaveBeenCalled();

    element.editMode = true;
    await flushPromises();
    element.shadowRoot.querySelector('lightning-button[title="Save"]').click();
    await flushPromises();
    expect(setPackage2Fields).toHaveBeenCalledTimes(1);
    expect(
      setPackage2Fields.mock.calls[0][0].filterWrapper.map(
        (field) => field.fieldName
      )
    ).not.toContain("RecommendedVersionId");
  });
  it("keeps a short list compact and disables loading when all versions are returned", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    get2GPPackageVersionList.mockResolvedValue([
      {
        subscriberPackageVersionId: "04t000000000001",
        versionNumber: "1.0.0-1"
      },
      {
        subscriberPackageVersionId: "04t000000000002",
        versionNumber: "1.1.0-1"
      }
    ]);
    element.editMode = true;
    document.body.appendChild(element);
    await flushPromises();

    const table = element.shadowRoot.querySelector("lightning-datatable");
    expect(table.data).toHaveLength(2);
    expect(table.enableInfiniteLoading).toBe(false);
    expect(
      table.parentElement.classList.contains("recommended-versions-scroll")
    ).toBe(false);
    table.dispatchEvent(new CustomEvent("loadmore"));
    await flushPromises();
    expect(get2GPPackageVersionList).toHaveBeenCalledTimes(1);
  });

  it("explains ineligible releases and guards against selecting one", async () => {
    const element = createElement("c-package-details-view", {
      is: PackageDetailsView
    });
    element.id = "0Ho000000000001";
    element.packageType = "Managed";
    element.name = "Package";
    const current = { subscriberPackageVersionId: "04t000000000001AAA" };
    const descendant = { subscriberPackageVersionId: "04t000000000002AAA" };
    const other = { subscriberPackageVersionId: "04t000000000003AAA" };
    get2GPPackageVersionList.mockResolvedValue([other, descendant, current]);
    getRecommendationEligibility.mockResolvedValue({
      currentVersionId: current.subscriberPackageVersionId,
      eligibleVersionIds: ["04t000000000002"]
    });
    setPackage2Fields.mockResolvedValue("success");
    element.editMode = true;
    document.body.appendChild(element);
    await flushPromises();

    const table = element.shadowRoot.querySelector("lightning-datatable");
    expect(table.disabledRows).toEqual([
      other.subscriberPackageVersionId,
      current.subscriberPackageVersionId
    ]);
    expect(
      table.data.map((row) => [
        row.recommendationEligible,
        row.recommendationStatus
      ])
    ).toEqual([
      [false, "Ineligible. Does not descend from the current recommendation."],
      [true, "Eligible"],
      [false, "Current recommendation"]
    ]);
    table.dispatchEvent(
      new CustomEvent("rowselection", { detail: { selectedRows: [other] } })
    );
    await flushPromises();
    expect(table.selectedRows).toEqual([]);

    element.shadowRoot.querySelector('lightning-button[title="Save"]').click();
    await flushPromises();
    expect(
      setPackage2Fields.mock.calls[0][0].filterWrapper.map(
        (field) => field.fieldName
      )
    ).not.toContain("RecommendedVersionId");
  });
});
