import { LightningElement, api, wire } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import setPackage2Fields from "@salesforce/apexContinuation/PackageVisualizerCtrl.setPackage2Fields";
import getRecommendationEligibility from "@salesforce/apexContinuation/PackageVisualizerCtrl.getRecommendationEligibility";
import get2GPPackageVersionList from "@salesforce/apexContinuation/PackageVisualizerCtrl.get2GPPackageVersionList";
import getPackageVersionBySubscriberId from "@salesforce/apex/PackageVisualizerCtrl.getPackageVersionBySubscriberId";
import getUser from "@salesforce/apex/PackageVisualizerCtrl.getUser";
import getUserName from "@salesforce/apex/PackageVisualizerCtrl.getUserName";
import {
  subscribe,
  unsubscribe,
  MessageContext
} from "lightning/messageService";
import Id from "@salesforce/user/Id";
import PACAKGEEDITMESSAGECHANNEL from "@salesforce/messageChannel/PackageEditMessageChannel__c";

const VERSION_PAGE_SIZE = 50;
const VERSION_COLUMNS = [
  { label: "Version Number", fieldName: "versionNumber" },
  { label: "Version Name", fieldName: "name" },
  { label: "Created Date", fieldName: "createdDate", type: "date" },
  { label: "Recommendation", fieldName: "recommendationStatus", wrapText: true }
];

export default class PackageDetailsView extends LightningElement {
  _id;
  @api
  get id() {
    return this._id;
  }
  set id(value) {
    if (this._id !== value) {
      this._id = value;
      this.resetVersionEditor();
      this.recommendedVersion = null;
      this.recommendedVersionError = false;
      this.loadingRecommendedVersion = false;
      this.displayRecommendedVersion = this.editMode;
    }
  }
  @api name;
  @api subscriberPackageId;
  @api namespacePrefix;
  @api description;
  @api isDeprecated;
  @api isOrgDependent;
  @api wasTransferred;
  @api appAnalyticsEnabled;
  @api dcPackage;
  @api convertedFromPackageId;
  _recommendedVersionId;
  @api
  get recommendedVersionId() {
    return this._recommendedVersionId;
  }
  set recommendedVersionId(value) {
    if (value !== this._recommendedVersionId) {
      this._recommendedVersionId = value;
      if (this.editMode) this.resetVersionEditor();
      this.displayRecommendedVersion = this.editMode;
      this.recommendedVersion = null;
      this.recommendedVersionError = false;
      this.loadingRecommendedVersion = false;
    }
  }
  @api distributionType;
  @api packageType;
  @api packageErrorUsername;
  @api packageCreatedDate;
  @api packageCreatedBy;
  @api packageLastModifiedDate;
  _editMode = false;
  @api
  get editMode() {
    return this._editMode;
  }
  set editMode(value) {
    const isEditing = Boolean(value);
    if (isEditing !== this._editMode) {
      this._editMode = isEditing;
      this.resetVersionEditor();
      if (isEditing) {
        this.displayRecommendedVersion = true;
      }
    }
  }

  versionColumns = VERSION_COLUMNS;
  availableVersions = [];
  recommendationEligibility;
  selectedVersion;
  versionPageRequested = false;
  loadingVersions = false;
  hasMoreVersions = false;
  versionLoadError = false;
  versionEditorSession = 0;

  get showVersionEditor() {
    return this.editMode && this.managedPackageView;
  }

  get recommendedVersionsTableClass() {
    if (this.loadingVersions && !this.hasAvailableVersions) {
      return "recommended-versions-table recommended-versions-loading";
    }
    return this.availableVersions.length >= VERSION_PAGE_SIZE
      ? "recommended-versions-table recommended-versions-scroll"
      : "recommended-versions-table";
  }

  get canLoadMoreVersions() {
    return this.hasMoreVersions && !this.loadingVersions;
  }

  get hasAvailableVersions() {
    return this.availableVersions.length > 0;
  }

  get noReleasedVersions() {
    return (
      this.versionPageRequested &&
      !this.loadingVersions &&
      !this.versionLoadError &&
      !this.hasAvailableVersions
    );
  }

  get selectedVersionRows() {
    return this.selectedVersion
      ? [this.selectedVersion.subscriberPackageVersionId]
      : [];
  }

  get disabledVersionRows() {
    return this.availableVersions
      .filter((version) => !version.recommendationEligible)
      .map((version) => version.subscriberPackageVersionId);
  }

  resetVersionEditor() {
    this.versionEditorSession += 1;
    this.availableVersions = [];
    this.recommendationEligibility = null;
    this.selectedVersion = null;
    this.versionPageRequested = false;
    this.loadingVersions = false;
    this.hasMoreVersions = false;
    this.versionLoadError = false;
  }

  async loadVersionPage() {
    if (
      this.loadingVersions ||
      (this.versionPageRequested && !this.hasMoreVersions)
    ) {
      return;
    }
    const session = this.versionEditorSession;
    const offset = this.availableVersions.length;
    this.versionPageRequested = true;
    this.loadingVersions = true;
    this.versionLoadError = false;
    try {
      const packageId = this.packageId;
      const versionPage = get2GPPackageVersionList({
        filterWrapper: [
          {
            fieldName: "Package2Id",
            value: this.packageId,
            dataType: "STRING"
          },
          { fieldName: "IsReleased", value: "true", dataType: "BOOLEAN" }
        ],
        minMajorVersion: null,
        maxMajorVersion: null,
        minMinorVersion: null,
        maxMinorVersion: null,
        sortedBy: "createdDate",
        sortDirection: "desc",
        versionLimit: String(VERSION_PAGE_SIZE),
        versionOffset: String(offset)
      });
      const [versions, eligibility] = await Promise.all([
        versionPage,
        this.recommendationEligibility ||
          getRecommendationEligibility({ packageId })
      ]);
      if (session !== this.versionEditorSession) return;
      this.recommendationEligibility = eligibility;
      const currentId = eligibility.currentVersionId?.slice(0, 15);
      const eligibleIds = new Set(eligibility.eligibleVersionIds);
      const rows = versions || [];
      this.availableVersions = this.availableVersions.concat(
        rows.map((version) => {
          const id = version.subscriberPackageVersionId?.slice(0, 15);
          const isCurrent = Boolean(currentId && id === currentId);
          const eligible = Boolean(
            id && !isCurrent && (!currentId || eligibleIds.has(id))
          );
          let status =
            "Ineligible. Does not descend from the current recommendation.";
          if (isCurrent) status = "Current recommendation";
          if (eligible) status = "Eligible";
          return {
            ...version,
            recommendationEligible: eligible,
            recommendationStatus: status
          };
        })
      );
      // The existing Tooling query uses SOQL OFFSET, whose maximum is 2000.
      this.hasMoreVersions =
        rows.length === VERSION_PAGE_SIZE &&
        this.availableVersions.length <= 2000;
    } catch (error) {
      if (session === this.versionEditorSession) {
        this.versionLoadError = true;
        this.hasMoreVersions = false;
      }
    } finally {
      if (session === this.versionEditorSession) this.loadingVersions = false;
    }
  }

  retryVersionPage() {
    this.versionPageRequested = false;
    this.loadVersionPage();
  }

  handleVersionSelection(event) {
    const selectedId = event.detail.selectedRows[0]?.subscriberPackageVersionId;
    this.selectedVersion = this.availableVersions.find(
      (version) =>
        version.recommendationEligible &&
        version.subscriberPackageVersionId === selectedId
    );
  }

  displayRecommendedVersion = false;
  recommendedVersion;
  recommendedVersionError = false;
  loadingRecommendedVersion = false;

  get recommendedVersionAccordionClass() {
    return this.displayRecommendedVersion
      ? "slds-section slds-var-m-horizontal_small slds-is-open"
      : "slds-section slds-var-m-horizontal_small";
  }

  toggleRecommendedVersion() {
    this.displayRecommendedVersion = !this.displayRecommendedVersion;
    if (
      this.displayRecommendedVersion &&
      !this.showVersionEditor &&
      this.recommendedVersionId &&
      !this.recommendedVersion &&
      !this.loadingRecommendedVersion
    ) {
      const subscriberPackageVersionId = this.recommendedVersionId;
      this.loadingRecommendedVersion = true;
      this.recommendedVersionError = false;
      getPackageVersionBySubscriberId({ subscriberPackageVersionId })
        .then((result) => {
          if (this.recommendedVersionId === subscriberPackageVersionId) {
            this.recommendedVersion = result;
            this.recommendedVersionError = !result;
          }
        })
        .catch(() => {
          if (this.recommendedVersionId === subscriberPackageVersionId) {
            this.recommendedVersionError = true;
          }
        })
        .finally(() => {
          if (this.recommendedVersionId === subscriberPackageVersionId) {
            this.loadingRecommendedVersion = false;
          }
        });
    }
  }

  userId = Id;
  displaySpinner = true;
  savingDetails = false;

  get showSpinner() {
    return this.displaySpinner || this.savingDetails;
  }

  displayEditErrorPopover;
  popoverBody;
  popoverTitle;
  packageUserId;
  packageUserName;
  hasRendered;

  subscription = null;
  @wire(MessageContext) messageContext;

  get managedPackageView() {
    return this.packageType === "Managed" ? true : false;
  }

  get packageId() {
    return this.id?.split("-").shift();
  }

  userFilter = {
    criteria: [
      {
        fieldPath: "IsActive",
        operator: "eq",
        value: true
      }
    ],
    filterLogic: "1"
  };

  userMatchingInfo = {
    primaryField: { fieldPath: "Name" },
    additionalFields: [{ fieldPath: "Username" }]
  };

  userDisplayInfo = {
    additionalFields: ["Username"]
  };

  connectedCallback() {
    this.subscription = subscribe(
      this.messageContext,
      PACAKGEEDITMESSAGECHANNEL,
      () => {
        // eslint-disable-next-line @lwc/lwc/no-api-reassignments
        this.editMode = true;
        this.displayRecommendedVersion = true;
        this.displayEditErrorPopover = false;
      }
    );
  }

  renderedCallback() {
    if (
      this.showVersionEditor &&
      this.displayRecommendedVersion &&
      this.packageId &&
      !this.versionPageRequested
    ) {
      this.loadVersionPage();
    }
    if (!this.hasRendered) {
      if (this.packageErrorUsername) {
        (async () => {
          await getUser({
            packageErrorUsername: this.packageErrorUsername
          })
            .then((result) => {
              this.displaySpinner = false;
              this.packageUserId = result.Id;
              this.packageUserName = result.Username;
            })
            .catch((error) => {
              console.error(error);
              this.displaySpinner = false;
            });
        })();
      } else {
        this.packageUserId = undefined;
        this.packageUsername = " ";
      }
    }
    this.displaySpinner = false;
  }

  disconnectedCallback() {
    unsubscribe(this.subscription);
    this.subscription = null;
    // eslint-disable-next-line @lwc/lwc/no-api-reassignments
    this.editMode = false;
  }

  handlePopoverClose() {
    this.displayEditErrorPopover = false;
  }

  handleCancel() {
    if (this.savingDetails) return;
    // eslint-disable-next-line @lwc/lwc/no-api-reassignments
    this.editMode = false;
    this.hasRendered = false;
    this.displayRecommendedVersion = false;
  }

  handlePackageUserChange(event) {
    this.packageUserId = event.detail.recordId;
    this.hasRendered = true;
  }

  async handleSave() {
    if (this.savingDetails) return;
    const packageId = this.packageId;
    const editSession = this.versionEditorSession;
    const selectedVersion = this.showVersionEditor
      ? this.selectedVersion
      : null;
    const selectedId = selectedVersion?.subscriberPackageVersionId;
    const recommendationChanged = Boolean(
      selectedId && selectedVersion.recommendationEligible
    );

    this.savingDetails = true;
    this.displayEditErrorPopover = false;
    try {
      const wrapper = [];
      this.template.querySelectorAll(".edit-field").forEach((input) => {
        if (input.type === "checkbox") {
          wrapper.push({
            fieldName: input.name,
            value: input.checked,
            dataType: "BOOLEAN"
          });
        } else if (input.value) {
          wrapper.push({
            fieldName: input.name,
            value: input.value,
            dataType: "STRING"
          });
        }
      });

      if (recommendationChanged) {
        wrapper.push({
          fieldName: "RecommendedVersionId",
          value: selectedId,
          dataType: "STRING"
        });
      }

      if (this.packageUserId) {
        try {
          const user = await getUserName({ packageUserId: this.packageUserId });
          wrapper.push({
            fieldName: "PackageErrorUsername",
            value: user.Username,
            dataType: "STRING"
          });
        } catch (error) {
          if (editSession === this.versionEditorSession) {
            this.dispatchEvent(
              new ShowToastEvent({
                title: "Something went wrong",
                message: "Could not save Package Error Username.",
                variant: "warning"
              })
            );
          }
        }
      } else if (this.packageUserId === null) {
        wrapper.push({
          fieldName: "PackageErrorUsername",
          value: "",
          dataType: "STRING"
        });
      }

      if (!wrapper.length || editSession !== this.versionEditorSession) return;
      const result = await setPackage2Fields({
        filterWrapper: wrapper,
        objectName: "Package2",
        objectId: packageId
      });
      if (editSession !== this.versionEditorSession) return;
      if (result !== "success") {
        const [error] = JSON.parse(result);
        this.popoverTitle = error?.errorCode || "Could not save package";
        this.popoverBody = error?.message || "Unable to update the package.";
        this.displayEditErrorPopover = true;
        return;
      }

      const username = wrapper.find(
        (item) => item.fieldName === "PackageErrorUsername"
      );
      // eslint-disable-next-line @lwc/lwc/no-api-reassignments
      if (username) this.packageErrorUsername = username.value;
      const appAnalytics = wrapper.find(
        (item) => item.fieldName === "AppAnalyticsEnabled"
      );
      // eslint-disable-next-line @lwc/lwc/no-api-reassignments
      if (appAnalytics) this.appAnalyticsEnabled = appAnalytics.value;
      this.hasRendered = false;
      // eslint-disable-next-line @lwc/lwc/no-api-reassignments
      this.editMode = false;
      if (recommendationChanged) {
        // eslint-disable-next-line @lwc/lwc/no-api-reassignments
        this.recommendedVersionId = selectedId;
        this.recommendedVersion = selectedVersion;
        this.displayRecommendedVersion = true;
      }
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Success",
          message: `${this.name} was successfully updated`,
          variant: "success"
        })
      );
      this.dispatchEvent(new CustomEvent("fieldupdate"));
    } catch (error) {
      if (editSession === this.versionEditorSession) {
        this.popoverTitle = "Could not save package";
        this.popoverBody =
          error?.body?.message ||
          error?.message ||
          "Unable to update the package.";
        this.displayEditErrorPopover = true;
      }
    } finally {
      this.savingDetails = false;
    }
  }

  inputRegexCheck(inputVal) {
    return inputVal === null || inputVal.match(/^ *$/) !== null;
  }
}
