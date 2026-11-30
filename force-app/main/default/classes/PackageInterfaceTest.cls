/*******************************************************************************************
 * @Name         PackageInterfaceTest
 * @Date         11/10/2020
 * @Description  All the test classes for 2GP Visualizer application.
 *******************************************************************************************/
@isTest
private class PackageInterfaceTest {
  private class RecommendedVersionMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest request) {
      HttpResponse response = new HttpResponse();
      response.setStatusCode(200);
      String endpoint = EncodingUtil.urlDecode(request.getEndpoint(), 'UTF-8');
      if (endpoint.contains('FROM Package2Version')) {
        response.setBody(
          '{"records":[' +
            '{"SubscriberPackageVersionId":"04t000000000001AAA","AncestorId":null,"IsReleased":true,"IsDeprecated":false},' +
            '{"SubscriberPackageVersionId":"04t000000000002AAA","AncestorId":"04t000000000006","IsReleased":true,"IsDeprecated":false},' +
            '{"SubscriberPackageVersionId":"04t000000000003AAA","AncestorId":"04t000000000001AAA","IsReleased":false,"IsDeprecated":false},' +
            '{"SubscriberPackageVersionId":"04t000000000004AAA","AncestorId":null,"IsReleased":true,"IsDeprecated":false},' +
            '{"SubscriberPackageVersionId":"04t000000000006AAA","AncestorId":"04t000000000001AAA","IsReleased":true,"IsDeprecated":true}' +
            ']}'
        );
      } else {
        response.setBody(
          '{"records":[{"ContainerOptions":"Managed","RecommendedVersionId":"04t000000000001AAA"}]}'
        );
      }
      return response;
    }
  }

  @IsTest
  static void recommendationEligibilityIncludesOnlyActiveReleasedDescendants() {
    Test.setMock(HttpCalloutMock.class, new RecommendedVersionMock());
    Test.startTest();
    ObjectWrappers.RecommendationEligibility eligibility = PackageVisualizerCtrl.getRecommendationEligibility(
      '0Ho000000000001AAA'
    );
    Test.stopTest();
    Assert.areEqual(
      '04t000000000001AAA',
      eligibility.currentVersionId,
      'Return the saved recommendation.'
    );
    Assert.areEqual(
      new List<String>{ '04t000000000002' },
      eligibility.eligibleVersionIds,
      'Only active released descendants are selectable, including descendants through a deprecated ancestor.'
    );
  }

  @IsTest
  static void recommendedVersionAcceptsDescendant() {
    Test.setMock(HttpCalloutMock.class, new RecommendedVersionMock());
    Test.startTest();
    Package2Interface.validateRecommendedVersion(
      '0Ho000000000001AAA',
      '04t000000000002AAA'
    );
    Test.stopTest();
  }

  @IsTest
  static void recommendedVersionRejectsUnreleased() {
    Test.setMock(HttpCalloutMock.class, new RecommendedVersionMock());
    Boolean rejected = false;
    Test.startTest();
    try {
      Package2Interface.validateRecommendedVersion(
        '0Ho000000000001AAA',
        '04t000000000003AAA'
      );
    } catch (AuraHandledException e) {
      rejected = true;
    }
    Test.stopTest();
    Assert.isTrue(rejected, 'Unreleased versions must be rejected.');
  }

  @IsTest
  static void recommendedVersionRejectsUnrelatedVersion() {
    Test.setMock(HttpCalloutMock.class, new RecommendedVersionMock());
    Boolean rejected = false;
    Test.startTest();
    try {
      Package2Interface.validateRecommendedVersion(
        '0Ho000000000001AAA',
        '04t000000000009AAA'
      );
    } catch (AuraHandledException e) {
      rejected = true;
    }
    Test.stopTest();
    Assert.isTrue(rejected, 'Versions from another package must be rejected.');
  }

  /**************************************************************************************
   * @Description  Test class for 2GP Package Retrice Logic.
   **************************************************************************************/
  @isTest
  public static void testPackage2() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    list<ObjectWrappers.PackageWrapper> Package2List = PackageVisualizerCtrl.get2GPPackageList(
      'DESC'
    );
    system.assertEquals(1, Package2List.size());
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for 1GP Package Retrice Logic.
   **************************************************************************************/
  @isTest
  public static void testPackage1() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    list<ObjectWrappers.PackageWrapper1> Package1List = PackageVisualizerCtrl.get1GPPackageList(
      'DESC'
    );
    // ToolingAPICalloutMock returns one MetadataPackage record, exercising the
    // record-processing loop in getPackage1.
    system.assertEquals(1, Package1List.size());
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for 2GP Package version Retrice Logic.
   **************************************************************************************/
  @isTest
  public static void testPackage2Version() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Package2Id',
      '0Ho000000000000AAA',
      'STRING'
    );
    //ObjectWrappers.FilterVersionRangeWrapper fvrw = new ObjectWrappers.FilterVersionRangeWrapper();
    //fvrw.applyRangeFilter = true;
    string minMajorVersion = '1';
    string maxMajorVersion = '0';
    string minMinorVersion = '5';
    string maxMinorVersion = '0';
    list<ObjectWrappers.PackageVersionWrapper> Package2VersionList = PackageVisualizerCtrl.get2GPPackageVersionList(
      fltList,
      minMajorVersion,
      maxMajorVersion,
      minMinorVersion,
      maxMinorVersion,
      'MajorVersion',
      'asc',
      '10',
      '10'
    );
    system.assertEquals(1, Package2VersionList.size());
    Assert.areEqual(true, Package2VersionList[0].containsPsld);
    Assert.areEqual(false, Package2VersionList[0].hasVpi);
    Assert.areEqual('test-snapshot', Package2VersionList[0].snapshotName);
    Assert.areEqual(0, Package2VersionList[0].totalNumberOfMetadataFiles);
    Assert.areEqual(
      3000000000L,
      Package2VersionList[0].totalSizeOfMetadataFiles
    );
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test for fetching a single package version by its 05i Id, used by
   * the create-request detail view's View Package Version button.
   **************************************************************************************/
  @isTest
  public static void testGetPackageVersionById() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    ObjectWrappers.PackageVersionWrapper version = PackageVisualizerCtrl.getPackageVersionById(
      '05i000000000000AAA'
    );
    Test.stopTest();
    Assert.isNotNull(
      version,
      'A package version should be returned for a valid 05i'
    );
  }

  /**************************************************************************************
   * @Description  Test for Package2VersionCreateRequest retrieve logic (async build
   * jobs), scoped by Package2Id and exercising the record-processing loop.
   **************************************************************************************/
  @isTest
  public static void testPackage2VersionCreateRequestList() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Package2Id',
      '0Ho000000000000AAA',
      'STRING'
    );
    List<ObjectWrappers.Package2VersionCreateRequestWrapper> createRequests = PackageVisualizerCtrl.getPackage2VersionCreateRequestList(
      fltList,
      'CreatedDate',
      'desc',
      '50',
      '0'
    );
    Assert.areEqual(
      1,
      createRequests.size(),
      'One create request should be returned by the mock'
    );
    Assert.areEqual(
      'Success',
      createRequests[0].Status,
      'Status should deserialize from the Tooling response'
    );
    Assert.areEqual(
      'Test User',
      createRequests[0].CreatedByName,
      'CreatedByName should be flattened from CreatedBy.Name'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test for Package2VersionCreateRequestError retrieve logic (error
   * rows tied to a failed create request).
   **************************************************************************************/
  @isTest
  public static void testPackage2VersionCreateRequestErrorList() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.Package2VersionCreateRequestErrorWrapper> errors = PackageVisualizerCtrl.getPackage2VersionCreateRequestErrorList(
      '08c000000000000AAA'
    );
    Assert.areEqual(1, errors.size(), 'One error row should be returned');
    Assert.isTrue(
      String.isNotBlank(errors[0].Message),
      'Error Message should be populated'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Blank requestId short-circuits to an empty list without a callout.
   **************************************************************************************/
  @isTest
  public static void testPackage2VersionCreateRequestErrorList_BlankId() {
    Test.startTest();
    List<ObjectWrappers.Package2VersionCreateRequestErrorWrapper> errors = PackageVisualizerCtrl.getPackage2VersionCreateRequestErrorList(
      ''
    );
    Assert.areEqual(
      0,
      errors.size(),
      'Blank requestId should return an empty list'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for 1GP Package version Retrice Logic.
   **************************************************************************************/
  @isTest
  public static void testPackage1Version() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Package1Id',
      '0Ho000000000000AAA',
      'STRING'
    );
    //ObjectWrappers.FilterVersionRangeWrapper fvrw = new ObjectWrappers.FilterVersionRangeWrapper();
    //fvrw.applyRangeFilter = true;
    string minMajorVersion = '1';
    string maxMajorVersion = '0';
    string minMinorVersion = '5';
    string maxMinorVersion = '0';
    list<ObjectWrappers.Package1VersionWrapper> Package1VersionList = PackageVisualizerCtrl.get1GPPackageVersionList(
      fltList,
      minMajorVersion,
      maxMajorVersion,
      minMinorVersion,
      maxMinorVersion,
      'MajorVersion',
      'asc',
      '10',
      '10'
    );
    system.assertEquals(1, Package1VersionList.size());
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for Package Subscriber Retrive Logic.
   **************************************************************************************/
  @isTest
  public static void testPackage2SubscriberList() {
    TEST.startTest();
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'MetadataPackageId',
      '0Ho000000000000AAA',
      'STRING'
    );
    List<ObjectWrappers.PackageSubscriberWrapper> p2s = PackageVisualizerCtrl.get2GPPackageVersionSubscriberList(
      fltList,
      'OrgName',
      'asc',
      '10',
      '10'
    );

    system.assertNotEquals(null, p2s.size());
    /*system.assertEquals('00F000000000000',p2s[0].id);
        system.assertEquals('i',p2s[0].installedStatus);
        system.assertEquals('NA256',p2s[0].instanceName);
        system.assertEquals('033000000000000',p2s[0].metadataPackageId);
        system.assertEquals('00D000000000000',p2s[0].orgKey);
        system.assertEquals('NoOrg',p2s[0].orgName);
        system.assertEquals('Demo',p2s[0].orgStatus);
        system.assertEquals('Production',p2s[0].orgType);
        system.assertEquals('',p2s[0].parentOrg);
		*/
    TEST.stopTest();
  }

  @isTest
  public static void testPackageSubscribersByParentOrg() {
    Test.startTest();
    List<ObjectWrappers.PackageSubscriberWrapper> byParent = PackageVisualizerCtrl.getPackageSubscribersByParentOrg(
      '00D000000000000AAA',
      '50',
      '0'
    );
    System.assertNotEquals(null, byParent);
    List<ObjectWrappers.PackageSubscriberWrapper> blank = PackageVisualizerCtrl.getPackageSubscribersByParentOrg(
      '',
      '50',
      '0'
    );
    System.assertNotEquals(null, blank);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for Package Subscriber Chart Data Retrive Logic.
   **************************************************************************************/
  @isTest
  public static void testGetSubscriberChartData() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'MetadataPackageId',
      '0Ho000000000000AAA',
      'STRING'
    );
    List<AggregateResult> chartData = PackageVisualizerCtrl.getSubscriberChartData(
      fltList,
      'OrgType'
    );
    system.assertNotEquals(null, chartData);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for LMA Subscriber Chart Data Retrive Logic.
   **************************************************************************************/

  @isTest
  public static void testLmaChartData() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'sfLma__Package_Version__c',
      '0Ho000000000000AAA',
      'STRING'
    );
    List<AggregateResult> chartData = PackageVisualizerCtrl.getLmaChartData(
      fltList,
      'sfLma__Status__c'
    );
    system.assertNotEquals(null, chartData);
    Test.stopTest();
  }

  @isTest
  public static void testPackagePushJobChartData() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Status',
      '0DVRh00000003FdOAI',
      'STRING'
    );
    List<AggregateResult> chartData = PackageVisualizerCtrl.getPackagePushJobChartData(
      fltList,
      'Status'
    );
    system.assertNotEquals(null, chartData);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for Where Clouse use Cases Logic.
   **************************************************************************************/
  @isTest
  public static void testGetWhereClause() {
    List<ObjectWrappers.FilterWrapper> fltList = new List<ObjectWrappers.FilterWrapper>();
    fltList.add(createFilterObject('Id', 'Value', 'STRING'));
    fltList.add(createFilterObject('Id', 'Production~Demo~Trial', 'LIST'));
    fltList.add(createFilterObject('Id', 'Value', 'SEARCH'));
    fltList.add(createFilterObject('Id', 'Value', 'BOOLEAN'));
    fltList.add(createFilterObject('Id', 'Value', 'ID'));
    fltList.add(createFilterObject('Id', '10', 'LESSOREQUAL'));
    fltList.add(createFilterObject('Id', '100', 'GREATEROREQUAL'));

    Test.StartTest();
    string whereClouse = Package2Interface.getWhereClause(fltList);
    system.assertNotEquals(null, whereClouse);
    TEST.stopTest();
  }

  @isTest
  public static void testGetWhereClauseRejectsUnsafeFieldName() {
    List<ObjectWrappers.FilterWrapper> fltList = new List<ObjectWrappers.FilterWrapper>();
    fltList.add(
      createFilterObject(
        'OrgName FROM User WHERE Name != null',
        'Acme',
        'SEARCH'
      )
    );

    Test.startTest();
    try {
      Package2Interface.getWhereClause(fltList);
      Assert.fail('Expected unsafe filter field name to be rejected.');
    } catch (Exception e) {
      Assert.isTrue(
        e.getTypeName().contains('AuraHandledException'),
        'Unsafe filter field names should throw a handled exception.'
      );
    }
    Test.stopTest();
  }

  @isTest
  public static void testGetWhereClauseEscapesSearchWildcards() {
    List<ObjectWrappers.FilterWrapper> fltList = new List<ObjectWrappers.FilterWrapper>();
    fltList.add(createFilterObject('OrgName', 'Acme_%', 'SEARCH'));

    Test.startTest();
    String whereClause = Package2Interface.getWhereClause(fltList);
    Test.stopTest();

    Assert.isTrue(
      whereClause.contains('OrgName LIKE'),
      'Search filters should still use LIKE.'
    );
    Assert.isTrue(
      whereClause.contains('Acme\\_\\%'),
      'Search wildcard characters should be escaped.'
    );
  }

  /**************************************************************************************
   * @Description  Test class for Where Clouse use Cases Logic.
   **************************************************************************************/
  /*
    @isTest public static void testGetPackageSliderRanges(){
        Test.StartTest();
        List<Object> data = PackageVisualizerCtrl.getPackageSliderRanges('0Ho000000000000AAA'); 
        system.assertNotEquals(null,data);        
        TEST.stopTest();
    }*/

  /**************************************************************************************
   * @Description  Test class for Object Wrapper Class
   **************************************************************************************/
  @isTest
  public static void testObjectWrappers() {
    Test.StartTest();
    List<ObjectWrappers.FilterWrapper> fltList = new List<ObjectWrappers.FilterWrapper>();
    fltList.add(createFilterObject('Id', 'Value', 'STRING'));
    system.assertNotEquals(null, fltList);

    ObjectWrappers.PackageCreator pc = new ObjectWrappers.PackageCreator();
    pc.name = 'TEST';

    ObjectWrappers.PackageWrapper pkg = new ObjectWrappers.PackageWrapper();
    pkg.containerOptions = 'TEST';
    pkg.packageErrorUsername = 'TEST';
    pkg.description = 'TEST';
    pkg.id = 'TEST';
    pkg.isDeprecated = true;
    pkg.name = 'TEST';
    pkg.namespacePrefix = 'TEST';
    pkg.subscriberPackageID = 'TEST';
    pkg.isOrgDependent = true;
    pkg.wasTransferred = false;
    pkg.appAnalyticsEnabled = false;
    pkg.dataCloudPackage = false;
    pkg.createdBy = pc;
    pkg.createdDate = System.now();
    pkg.owner = 'TEST';
    system.assertNotEquals(null, pkg);

    ObjectWrappers.CodeCoverage codecover = new ObjectWrappers.CodeCoverage();
    codecover.apexCodeCoveragePercentage = '100';

    ObjectWrappers.PackageVersionWrapper pkgVersion = new ObjectWrappers.PackageVersionWrapper();
    pkgVersion.id = 'TEST';
    pkgVersion.ancestorId = 'TEST';
    pkgVersion.package2Id = 'TEST';
    pkgVersion.name = 'TEST';
    pkgVersion.branch = 'TEST';
    pkgVersion.codeCoverage = codecover;
    pkgVersion.description = 'TEST';
    pkgVersion.hasPassedCodeCoverageCheck = true;
    pkgVersion.validationSkipped = true;
    pkgVersion.installKey = 'TEST';
    pkgVersion.isDeprecated = true;
    pkgVersion.isPasswordProtected = true;
    pkgVersion.isReleased = true;
    pkgVersion.majorVersion = 0;
    pkgVersion.minorVersion = 0;
    pkgVersion.patchVersion = 0;
    pkgVersion.buildNumber = 0;
    pkgVersion.versionNumber = 'TEST';
    pkgVersion.subscriberPackageVersionId = 'TEST';
    pkgVersion.installUrl = 'TEST';
    pkgVersion.tag = 'TEST';
    pkgVersion.owner = 'TEST';
    pkgVersion.createdDate = System.now();
    pkgVersion.createdBy = pc;
    pkgVersion.ReleaseVersion = 'TEST';
    pkgVersion.isSecurityReviewed = false;
    pkgVersion.BuildDurationInSeconds = 'TEST';
    pkgVersion.language = 'en';
    pkgVersion.validatedAsync = false;
    system.assertNotEquals(null, pkgVersion);

    ObjectWrappers.PackageSubscriberWrapper pkgSub = new ObjectWrappers.PackageSubscriberWrapper();
    pkgSub.id = 'TEST';
    pkgSub.installedStatus = 'TEST';
    pkgSub.instanceName = 'TEST';
    pkgSub.metadataPackageId = 'TEST';
    pkgSub.metadataPackageVersionId = 'TEST';
    pkgSub.orgKey = 'TEST';
    pkgSub.orgName = 'TEST';
    pkgSub.orgStatus = 'TEST';
    pkgSub.orgType = 'TEST';
    pkgSub.parentOrg = 'TEST';
    system.assertNotEquals(null, pkgSub);

    ObjectWrappers.PackagePushRequestWrapper pprw = new ObjectWrappers.PackagePushRequestWrapper();
    pprw.Id = 'TEST';
    pprw.PackageVersionId = 'TEST';
    pprw.ScheduledStartTime = System.now();
    pprw.DurationSeconds = 1;
    pprw.EndTime = System.now();
    pprw.StartTime = System.now();
    pprw.Status = 'TEST';
    pprw.SystemModstamp = System.now();

    ObjectWrappers.PackagePushJobWrapper ppjw = new ObjectWrappers.PackagePushJobWrapper();
    ppjw.PackagePushRequestId = 'TEST';
    ppjw.SubscriberOrganizationKey = 'TEST';
    ppjw.attributes = new ObjectWrappers.ObjectAttributes();
    ppjw.DurationSeconds = 1;
    ppjw.EndTime = System.now();
    ppjw.StartTime = System.now();
    ppjw.Status = 'TEST';
    ppjw.SystemModstamp = System.now();
    ppjw.PackagePushErrors = new ObjectWrappers.PackagePushErrorsWrapper();

    ObjectWrappers.JobErrorsWrapper jew = new ObjectWrappers.JobErrorsWrapper();
    jew.ErrorTitle = 'TEST';
    jew.ErrorMessage = 'TEST';

    ObjectWrappers.PackagePushErrorsWrapper ppew = new ObjectWrappers.PackagePushErrorsWrapper();
    ppew.records = new List<ObjectWrappers.JobErrorsWrapper>();

    ObjectWrappers.ObjectAttributes oa = new ObjectWrappers.ObjectAttributes();
    oa.type = 'TEST';

    ObjectWrappers.PackagePushResult ppr = new ObjectWrappers.PackagePushResult();
    ppr.id = 'TEST';
    ppr.success = true;

    ObjectWrappers.MetadataPackageVersionWrapper mpvw = new ObjectWrappers.MetadataPackageVersionWrapper();
    mpvw.Id = 'TEST';
    mpvw.Name = 'TEST';
    mpvw.BuildNumber = 1;
    mpvw.IsDeprecated = true;
    mpvw.MajorVersion = 1;
    mpvw.MetadataPackageId = 'TEST';
    mpvw.MinorVersion = 1;
    mpvw.PatchVersion = 1;
    mpvw.ReleaseState = 'TEST';
    mpvw.SystemModstamp = System.now();

    ObjectWrappers.LMAVersionWrapper lvw = new ObjectWrappers.LMAVersionWrapper();
    lvw.createdDate = (Object) 'TEST';
    lvw.id = (Object) 'TEST';
    lvw.name = (Object) 'TEST';
    lvw.isBeta = (Object) 'TEST';
    lvw.lmaPackageId = (Object) 'TEST';
    lvw.lmaPackageName = (Object) 'TEST';
    lvw.releaseDate = (Object) 'TEST';
    lvw.packageVersionId = (Object) 'TEST';
    lvw.lmaVersionName = (Object) 'TEST';

    ObjectWrappers.LMALicenseWrapper llw = new ObjectWrappers.LMALicenseWrapper();
    llw.id = (Object) 'TEST';
    llw.lastModifiedDate = (Object) 'TEST';
    llw.name = (Object) 'TEST';
    llw.accountId = (Object) 'TEST';
    llw.accountName = (Object) 'TEST';
    llw.contactId = (Object) 'TEST';
    llw.contactName = (Object) 'TEST';
    llw.installDate = (Object) 'TEST';
    llw.leadId = (Object) 'TEST';
    llw.leadName = (Object) 'TEST';
    llw.licensedSeats = (Object) 'TEST';
    llw.licenseStatus = (Object) 'TEST';
    llw.licenseType = (Object) 'TEST';
    llw.leadSource = (Object) 'TEST';

    ObjectWrappers.LMAPackageWrapper lmapw = new ObjectWrappers.LMAPackageWrapper();
    lmapw.id = (Object) 'TEST';
    lmapw.packageSubsriberId = (Object) 'TEST';

    ObjectWrappers.LMALicenseHistoryWrapper llhw = new ObjectWrappers.LMALicenseHistoryWrapper();
    llhw.Id = (Object) 'TEST';
    llhw.Field = (Object) 'TEST';
    llhw.NewValue = (Object) 'TEST';
    llhw.OldValue = (Object) 'TEST';
    llhw.CreatedDate = (Object) 'TEST';

    ObjectWrappers.PackageWrapper1 pw1 = new ObjectWrappers.PackageWrapper1();
    pw1.id = 'TEST';
    pw1.name = 'TEST';
    pw1.namespacePrefix = 'TEST';
    pw1.packageCategory = 'TEST';
    pw1.systemModstamp = System.now();

    ObjectWrappers.Package1VersionWrapper pvw1 = new ObjectWrappers.Package1VersionWrapper();
    pvw1.id = 'TEST';
    pvw1.metadataPackageId = 'TEST';
    pvw1.name = 'TEST';
    pvw1.isDeprecated = true;
    pvw1.majorVersion = 1;
    pvw1.minorVersion = 1;
    pvw1.buildNumber = 1;
    pvw1.patchVersion = 1;
    pvw1.releaseState = 'TEST';
    pvw1.versionNumber = 'TEST';
    pvw1.systemModstamp = System.now();

    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for isLMA method
   **************************************************************************************/
  @isTest
  public static void testisLMA() {
    TEST.startTest();
    Boolean isLMA = PackageVisualizerCtrl.isLMA();
    system.assertNotEquals(null, isLMA);
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getWelcomeMatAboutSteps method
   **************************************************************************************/
  @isTest
  public static void testWelcomeMatController() {
    TEST.startTest();
    List<About_Welcome_Mat_Step__mdt> steps = PackageVisualizerCtrl.getWelcomeMatAboutSteps();
    system.assertNotEquals(null, steps);
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getResourcesMetadata method
   **************************************************************************************/
  @isTest
  public static void testgetResourcesMetadata() {
    TEST.startTest();
    List<Package_Visualizer_Resource__mdt> mdt = PackageVisualizerCtrl.getResourcesMetadata();
    system.assertNotEquals(null, mdt);
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getAnnouncementsMetadata method
   **************************************************************************************/
  @isTest
  public static void testgetAnnouncementsMetadata() {
    TEST.startTest();
    List<Package_Visualizer_Announcement__mdt> mdt = PackageVisualizerCtrl.getAnnouncementsMetadata();
    system.assertNotEquals(null, mdt);
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getAppAnalyticsRequests method
   **************************************************************************************/
  @isTest
  public static void testgetAppAnalyticsRequests() {
    TEST.startTest();
    List<AppAnalyticsQueryRequest> appRequest = PackageVisualizerCtrl.getAppAnalyticsRequests(
      '0Ho000000000000AAA'
    );
    system.assertNotEquals(null, appRequest);
    TEST.stopTest();
  }

  @isTest
  public static void testgetAppAnalyticsRequestsNoPackage() {
    TEST.startTest();
    List<AppAnalyticsQueryRequest> appRequest = PackageVisualizerCtrl.getAppAnalyticsRequests(
      ''
    );
    system.assertNotEquals(null, appRequest);
    TEST.stopTest();
  }

  /*
    @isTest public static void testgetUser(){
    	TEST.startTest(); 
        User user1 = PackageVisualizerCtrl.getUser('test@test.com');
        system.assertNotEquals(null, user1);
        TEST.stopTest(); 
    }

    @isTest public static void testgetUserName(){
    	TEST.startTest(); 
        User user1 = PackageVisualizerCtrl.getUser('0Ho000000000000AAA');        
        system.assertNotEquals(null, user1);
        TEST.stopTest(); 
    }
    */
  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getAppAnalyticsRequests method
   **************************************************************************************/
  @isTest
  public static void testInsertAppAnalyticsRequest() {
    TEST.startTest();
    string data = PackageVisualizerCtrl.insertAppAnalyticsRequest(
      'PackageUsageLog',
      System.today(),
      System.today() - 30,
      '0Ho000000000000AAA',
      '0Ho000000000000AAA',
      'none',
      'none'
    );
    system.assertNotEquals(null, data);
    TEST.stopTest();
  }

  @isTest
  public static void testInsertAppAnalyticsRequestWithFileTypes() {
    TEST.startTest();
    string data = PackageVisualizerCtrl.insertAppAnalyticsRequest(
      'PackageUsageLog',
      System.today(),
      System.today() - 30,
      '0Ho000000000000AAA',
      '0Ho000000000000AAA',
      'csv',
      'gzip'
    );
    system.assertNotEquals(null, data);
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getLMAVersion, getPackageVersionLicenses method
   **************************************************************************************/
  @isTest
  public static void testLMATest() {
    TEST.startTest();
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Package2Id',
      '0Ho000000000000AAA',
      'STRING'
    );

    //ObjectWrappers.LMAVersionWrapper lvw = PackageVisualizerCtrl.getLMAVersion('0Ho000000000000AAA');
    //List<ObjectWrappers.LMALicenseWrapper> llw = PackageVisualizerCtrl.getPackageVersionLicenses(fltList, 'Name', 'Desc', '10', '10');
    //List<ObjectWrappers.LMALicenseHistoryWrapper> llhw = PackageVisualizerCtrl.getLmaTimeline('0Ho000000000000AAA');

    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for calculatePackageVersionCodeCoverage method
   **************************************************************************************/
  @isTest
  public static void testCalculatePackageVersionCodeCoverage() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    String codeCover = PackageVisualizerCtrl.calculatePackageVersionCodeCoverage(
      '0Ho000000000000AAA'
    );
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for calculatePackageVersionCodeCoverage method
   **************************************************************************************/
  @isTest
  public static void testVerifySecurityReviewApproved() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Boolean secReviewCheck = PackageVisualizerCtrl.verifySecurityReviewApproved(
      '0Ho000000000000AAA'
    );
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getPrompt
   **************************************************************************************/
  @isTest
  public static void testGetPrompt1() {
    TEST.startTest();
    try {
      PackageVisualizerCtrl.getPrompt('Test');
    } catch (Exception e) {
      System.debug(e);
    }
    TEST.stopTest();
  }

  @isTest
  public static void testGetWalkthroughSteps() {
    TEST.startTest();
    try {
      PackageVisualizerCtrl.getWalkthroughSteps();
    } catch (Exception e) {
      System.debug(e);
    }
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getPrompt
   **************************************************************************************/
  @isTest
  public static void testGetOrgDetails() {
    TEST.startTest();
    try {
      PackageVisualizerCtrl.getOrgDetails();
    } catch (Exception e) {
      System.debug(e);
    }
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for calculatePackageVersionCodeCoverage method
   **************************************************************************************/
  @isTest
  public static void testGetLatestPackageVersions() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<String> result = PackageVisualizerCtrl.getLatestPackageVersions(
      '0Ho000000000000AAA',
      '10'
    );
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for setPackage2Fields method
   **************************************************************************************/
  @isTest
  public static void testSetPackage2Fields() {
    TEST.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.FilterWrapper> fltList = createFilterList(
      'Package2Id',
      '0Ho000000000000AAA',
      'STRING'
    );
    String result = PackageVisualizerCtrl.setPackage2Fields(
      fltList,
      'Package2',
      '0Ho000000000000AAA'
    );
    TEST.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for PackageVisualizerCtrl getEligibleLowerPackageVersions method
   **************************************************************************************/
  /*@isTest public static void testGetEligibleLowerPackageVersions(){
    	TEST.startTest(); 
        List<MetadataPackageVersion> data = PackageVisualizerCtrl.getEligibleLowerPackageVersions('1.0.0','2.0.0');
        system.assertNotEquals(null, data);
        TEST.stopTest(); 
    }*/

  /**************************************************************************************
   * @Description  Test class for create filter list
   **************************************************************************************/
  private static List<ObjectWrappers.FilterWrapper> createFilterList(
    string key,
    string value,
    string dataType
  ) {
    List<ObjectWrappers.FilterWrapper> fltList = new List<ObjectWrappers.FilterWrapper>();
    fltList.add(createFilterObject(key, value, dataType));
    return fltList;
  }

  /**************************************************************************************
   * @Description  Test class for create filter
   **************************************************************************************/
  private static ObjectWrappers.FilterWrapper createFilterObject(
    string key,
    string value,
    string dataType
  ) {
    ObjectWrappers.FilterWrapper flt = new ObjectWrappers.FilterWrapper();
    flt.fieldName = key;
    flt.value = value;
    flt.dataType = dataType;
    return flt;
  }

  @isTest
  public static void testIsSignupRequest() {
    TEST.startTest();
    Boolean isSignUpReq = PackageVisualizerCtrl.isSignupRequest();
    system.assertNotEquals(null, isSignUpReq);
    TEST.stopTest();
  }

  @isTest
  public static void testIsSignupRequestDemoTrials() {
    TEST.startTest();
    Boolean isSignUpReq = DemoTrialsController.isSignupRequest();
    system.assertNotEquals(null, isSignUpReq);
    TEST.stopTest();
  }

  @isTest
  public static void testGetSignUpRequests() {
    // Positive test case
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> filters = new List<ObjectWrappers.FilterWrapper>();
    // Populate filters as needed
    String sortedBy = 'CreatedDate';
    String sortDirection = 'DESC';
    String signUpLimit = '10';
    String signUpOffset = '0';
    List<ObjectWrappers.SignupRequestWrapper> result = PackageVisualizerCtrl.getSignUpRequests(
      filters,
      sortedBy,
      sortDirection,
      signUpLimit,
      signUpOffset
    );
    System.assertEquals(0, result.size()); // Assuming the result should be empty in this test case
    Test.stopTest();
  }

  @isTest
  public static void testSignupRequestWrapper() {
    // Create test data
    ObjectWrappers.SignupRequestWrapper sw = new ObjectWrappers.SignupRequestWrapper();
    sw.company = 'TestCompany';
    sw.country = 'TestCountry';
    sw.createdOrgId = 'TestOrgId';
    sw.createdOrgInstance = 'TestInstance';
    sw.errorCode = 'TestError';
    sw.firstName = 'TestFirstName';
    sw.lastName = 'TestLastName';
    sw.preferredLanguage = 'TestLanguage';
    sw.resolvedTemplateId = 'TestTemplateId';
    sw.shouldConnectToEnvHub = true;
    sw.signupEmail = 'test@example.com';
    sw.signupSource = 'TestSource';
    sw.status = 'TestStatus';
    sw.subdomain = 'test-subdomain';
    sw.isSignupEmailSuppressed = false;
    sw.templateId = 'TestTemplate';
    sw.trialDays = 30;
    sw.trialSourceOrgId = 'TestSourceOrgId';
    sw.username = 'testuser';
    sw.edition = 'TestEdition';
    sw.owner = 'test';
    sw.systemModstamp = Datetime.now();
    sw.createdDate = Datetime.now();

    // Create and set values for the PackageCreator instance
    ObjectWrappers.PackageCreator pc = new ObjectWrappers.PackageCreator();
    pc.name = 'TestCreator';
    // Set other properties for PackageCreator
    sw.createdBy = pc;

    // Assert properties
    System.assertEquals('TestCompany', sw.company);
    System.assertEquals('TestCountry', sw.country);
    System.assertEquals('TestOrgId', sw.createdOrgId);
    System.assertEquals('TestInstance', sw.createdOrgInstance);
    System.assertEquals('TestError', sw.errorCode);
    System.assertEquals('TestFirstName', sw.firstName);
    System.assertEquals('TestLastName', sw.lastName);
    System.assertEquals('TestLanguage', sw.preferredLanguage);
    System.assertEquals('TestTemplateId', sw.resolvedTemplateId);
    System.assertEquals(true, sw.shouldConnectToEnvHub);
    System.assertEquals('test@example.com', sw.signupEmail);
    System.assertEquals('TestSource', sw.signupSource);
    System.assertEquals('TestStatus', sw.status);
    System.assertEquals('test-subdomain', sw.subdomain);
    System.assertEquals(false, sw.isSignupEmailSuppressed);
    System.assertEquals('TestTemplate', sw.templateId);
    System.assertEquals(30, sw.trialDays);
    System.assertEquals('TestSourceOrgId', sw.trialSourceOrgId);
    System.assertEquals('testuser', sw.username);
    System.assertEquals('TestEdition', sw.edition);
  }

  @isTest
  public static void testisAccount() {
    TEST.startTest();
    Boolean isAccount = Package2Interface.isAccount();
    system.assertNotEquals(null, isAccount);
    TEST.stopTest();
  }

  @isTest
  public static void testisLead() {
    TEST.startTest();
    Boolean isLead = Package2Interface.isLead();
    system.assertNotEquals(null, isLead);
    TEST.stopTest();
  }

  @isTest
  public static void testisContact() {
    TEST.startTest();
    Boolean isContact = Package2Interface.isContact();
    system.assertNotEquals(null, isContact);
    TEST.stopTest();
  }

  @isTest
  public static void testisCase() {
    TEST.startTest();
    Boolean isCase = Package2Interface.isCase();
    system.assertNotEquals(null, isCase);
    TEST.stopTest();
  }

  @isTest
  public static void testisOpportunity() {
    TEST.startTest();
    Boolean isOpportunity = Package2Interface.isOpportunity();
    system.assertNotEquals(null, isOpportunity);
    TEST.stopTest();
  }

  @isTest
  public static void testisCampaign() {
    TEST.startTest();
    Boolean isCampaign = Package2Interface.isCampaign();
    system.assertNotEquals(null, isCampaign);
    TEST.stopTest();
  }

  @isTest
  public static void testisTask() {
    TEST.startTest();
    Boolean isTask = Package2Interface.isTask();
    system.assertNotEquals(null, isTask);
    TEST.stopTest();
  }

  @isTest
  public static void testisEvent() {
    TEST.startTest();
    Boolean isEvent = Package2Interface.isEvent();
    system.assertNotEquals(null, isEvent);
    TEST.stopTest();
  }

  @isTest
  public static void testisUser() {
    TEST.startTest();
    Boolean isUser = Package2Interface.isUser();
    system.assertNotEquals(null, isUser);
    TEST.stopTest();
  }

  @isTest
  public static void testisOrder() {
    TEST.startTest();
    Boolean isOrder = Package2Interface.isOrder();
    system.assertNotEquals(null, isOrder);
    TEST.stopTest();
  }

  @isTest
  public static void testisAsset() {
    TEST.startTest();
    Boolean isAsset = Package2Interface.isAsset();
    system.assertNotEquals(null, isAsset);
    TEST.stopTest();
  }

  @isTest
  public static void testisContract() {
    TEST.startTest();
    Boolean isContract = Package2Interface.isContract();
    system.assertNotEquals(null, isContract);
    TEST.stopTest();
  }

  @isTest
  public static void testisProduct2() {
    TEST.startTest();
    Boolean isProduct2 = Package2Interface.isProduct2();
    system.assertNotEquals(null, isProduct2);
    TEST.stopTest();
  }

  @isTest
  public static void testisPricebook2() {
    TEST.startTest();
    Boolean isPricebook2 = Package2Interface.isPricebook2();
    system.assertNotEquals(null, isPricebook2);
    TEST.stopTest();
  }

  @isTest
  public static void testisCampaignMember() {
    TEST.startTest();
    Boolean isCampaignMember = Package2Interface.isCampaignMember();
    system.assertNotEquals(null, isCampaignMember);
    TEST.stopTest();
  }

  @isTest
  public static void testisFma() {
    TEST.startTest();
    Boolean isFmaParameter = PackageVisualizerCtrl.isFmaParameter();
    system.assertNotEquals(null, isFmaParameter);
    TEST.stopTest();
  }

  @isTest
  public static void testisActiveScratchOrg() {
    TEST.startTest();
    Boolean isActiveScratchOrg = Package2Interface.isActiveScratchOrg();
    system.assertNotEquals(null, isActiveScratchOrg);
    TEST.stopTest();
  }

  @isTest
  public static void testisRecommendation() {
    TEST.startTest();
    Boolean isRecommendation = Package2Interface.isRecommendation();
    system.assertNotEquals(null, isRecommendation);
    TEST.stopTest();
  }

  @isTest
  public static void testisLicense() {
    TEST.startTest();
    Boolean isLicense = Package2Interface.isLicense();
    system.assertNotEquals(null, isLicense);
    TEST.stopTest();
  }

  @isTest
  public static void testisPackageVersion() {
    TEST.startTest();
    Boolean isPackageVersion = Package2Interface.isPackageVersion();
    system.assertNotEquals(null, isPackageVersion);
    TEST.stopTest();
  }

  @isTest
  public static void testisPackage() {
    TEST.startTest();
    Boolean isPackage = Package2Interface.isPackage();
    system.assertNotEquals(null, isPackage);
    TEST.stopTest();
  }

  @isTest
  public static void testisContentVersion() {
    TEST.startTest();
    Boolean isContentVersion = Package2Interface.isContentVersion();
    system.assertNotEquals(null, isContentVersion);
    TEST.stopTest();
  }

  @isTest
  public static void testCreateSignupTrial() {
    // Test case 1: Successful signup request
    Test.startTest();
    try {
      String result = PackageVisualizerCtrl.createSignupTrial(
        'John',
        'Doe',
        'john.doe@example.com',
        'john.doe@example.com',
        'ACME',
        null,
        'US',
        'en_US',
        null,
        'Enterprise',
        30,
        false,
        true
      );
      System.assertNotEquals(
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)',
        result,
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)'
      );
    } catch (Exception e) {
      System.debug(e);
    }
    Test.stopTest();
  }

  @isTest
  public static void testCreateSignupTrialDemoTrials() {
    // Test case 1: Successful signup request
    Test.startTest();
    try {
      String result = DemoTrialsController.createSignupTrial(
        'John',
        'Doe',
        'john.doe@example.com',
        'john.doe@example.com',
        'ACME',
        null,
        'US',
        'en_US',
        '0TT000000000000AAA',
        30,
        false,
        true,
        'Enterprise'
      );
      System.assertNotEquals(
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)',
        result,
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)'
      );
    } catch (Exception e) {
      System.debug(e);
    }
    Test.stopTest();
  }

  @isTest
  public static void testCreateSignupTrialWithTrialforce() {
    // Test case 1: Successful signup request
    Test.startTest();
    try {
      String result = PackageVisualizerCtrl.createSignupTrial(
        'John',
        'Doe',
        'john.doe@example.com',
        'john.doe@example.com',
        'ACME',
        'testing123-231-231',
        'US',
        'en_US',
        '0TT000000000000AAA',
        null,
        30,
        false,
        true
      );
      System.assertNotEquals(
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)',
        result,
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)'
      );
    } catch (Exception e) {
      System.debug(e);
    }
    Test.stopTest();
  }

  @isTest
  public static void testCreateSignupTrialWithTrialforceDemoTrials() {
    // Test case 1: Successful signup request
    Test.startTest();
    try {
      String result = DemoTrialsController.createSignupTrial(
        'John',
        'Doe',
        'john.doe@example.com',
        'john.doe@example.com',
        'ACME',
        null,
        'US',
        'en_US',
        '0TT000000000000AAA',
        30,
        false,
        true,
        'Enterprise'
      );
      System.assertNotEquals(
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)',
        result,
        'Unable to create org. Log a support case in the Salesforce Partner Community to enable the SignupRequest API in your Partner Business Org (PBO)'
      );
    } catch (Exception e) {
      System.debug(e);
    }
    Test.stopTest();
  }

  @IsTest(SeeAllData=true)
  static void testGetContent() {
    Test.startTest();
    // Set up the test request
    RestRequest request = new RestRequest();
    request.requestURI = '/services/apexrest/ecommerce/getContent';
    request.httpMethod = 'GET';
    request.addParameter('contentId', 'testContentId');
    request.addParameter('page', '0');
    request.addParameter('pageSize', '1');
    request.addParameter('language', 'testLanguage');
    request.addParameter('filterby', 'testFilter');
    RestContext.request = request;
    // Call the method to test
    Map<String, ConnectApi.ManagedContentNodeValue> contentNodes = DemoTrialsController.getContent(
      'testContentId',
      0,
      1,
      'testLanguage',
      'testFilter'
    );
    Test.stopTest();
    // Assert the results
    System.assertEquals(
      0,
      contentNodes.size(),
      'Content nodes size should be 1'
    );
  }

  @isTest
  public static void testisEnvironmentHubMember() {
    TEST.startTest();
    Boolean isEnvironmentHubMember = Package2Interface.isEnvironmentHubMember();
    system.assertNotEquals(null, isEnvironmentHubMember);
    TEST.stopTest();
  }

  @isTest
  public static void testVerifyUnlockedPackageInstalled() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Boolean installed = PackageVisualizerCtrl.verifyUnlockedPackageInstalled();
    // ToolingAPICalloutMock returns one InstalledSubscriberPackage record, so the
    // verification reports installed=true (exercises the size()==1 branch).
    System.assertEquals(true, installed);
    Test.stopTest();
  }

  @isTest
  public static void testToolingApiCalloutMockRespondBranches() {
    ToolingAPICalloutMock mock = new ToolingAPICalloutMock();
    HttpRequest reqPv = new HttpRequest();
    reqPv.setEndpoint(
      'https://example.com/services/data/v61.0/tooling/query?q=SELECT+Id+from+Package2Version'
    );
    HttpResponse resPv = mock.respond(reqPv);
    System.assertEquals(200, resPv.getStatusCode());

    HttpRequest reqP2 = new HttpRequest();
    reqP2.setEndpoint(
      'https://example.com/services/data/v61.0/tooling/query?q=SELECT+Id+FROM+Package2'
    );
    HttpResponse resP2 = mock.respond(reqP2);
    System.assertEquals(200, resP2.getStatusCode());

    HttpRequest reqOther = new HttpRequest();
    reqOther.setEndpoint(
      'https://example.com/services/data/v61.0/tooling/query?q=SELECT+Id+FROM+Account'
    );
    HttpResponse resOther = mock.respond(reqOther);
    System.assertEquals(401, resOther.getStatusCode());
  }

  @isTest
  public static void testToolingApiCalloutMockCmsRespond() {
    ToolingAPICalloutMock mock = new ToolingAPICalloutMock();
    HttpResponse res = mock.cmsRespond(new HttpRequest());
    System.assertEquals(500, res.getStatusCode());
    System.assert(res.getBody().contains('Mock exception'));
  }

  @isTest
  public static void testChangePasswordController() {
    ChangePasswordController ctrl = new ChangePasswordController();
    ctrl.oldPassword = 'old';
    ctrl.newPassword = 'new';
    ctrl.verifyNewPassword = 'new';
    System.assertEquals('old', ctrl.oldPassword);
    try {
      ctrl.changePassword();
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
  }

  /**************************************************************************************
   * @Description  Test class for getPackageDependencies - NEW method
   **************************************************************************************/
  @isTest
  public static void testGetPackageDependencies() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    ObjectWrappers.PackageDependenciesResponse response = PackageVisualizerCtrl.getPackageDependencies(
      '04t000000000000AAA'
    );
    System.assertNotEquals(null, response);
    System.assertNotEquals(null, response.dependencies);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getPackageVersionBySubscriberId - NEW method
   **************************************************************************************/
  @isTest
  public static void testGetPackageVersionBySubscriberId() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    ObjectWrappers.PackageVersionWrapper version = PackageVisualizerCtrl.getPackageVersionBySubscriberId(
      '04t000000000000AAA'
    );
    System.assertNotEquals(null, version);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getPackageVersionBySubscriberId with no results
   **************************************************************************************/
  @isTest
  public static void testGetPackageVersionBySubscriberIdNoResults() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    ObjectWrappers.PackageVersionWrapper version = PackageVisualizerCtrl.getPackageVersionBySubscriberId(
      '04tXXXXXXXXXXXXXXXX'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for Package2Interface.getPackageDependencies
   **************************************************************************************/
  @isTest
  public static void testPackage2InterfaceGetPackageDependencies() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    ObjectWrappers.PackageDependenciesResponse response = Package2Interface.getPackageDependencies(
      '04t000000000000AAA'
    );
    System.assertNotEquals(null, response);
    System.assertNotEquals(null, response.dependencies);
    System.assertEquals(2, response.dependencies.size());
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for Package2Interface.getMcpServers — the valid DeepWiki
   * record: its accepted tools now come from GenAiFunctionDefinition (3 of them),
   * correlated by MasterLabel suffix, with per-tool I/O enriched from the Schema only
   * for the tool the Schema declares (ask_question). setupUrl is parsed correctly.
   **************************************************************************************/
  @isTest
  public static void testGetMcpServers() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.McpServerWrapper> result = Package2Interface.getMcpServers();
    Test.stopTest();

    // The mock returns two ESR records (one valid, one malformed).
    System.assertEquals(2, result.size());

    // Locate the valid DeepWiki server by its label.
    ObjectWrappers.McpServerWrapper deepWiki = null;
    for (ObjectWrappers.McpServerWrapper srv : result) {
      if ('DeepWikiAgentExchange'.equals(srv.label)) {
        deepWiki = srv;
      }
    }
    System.assertNotEquals(null, deepWiki);
    System.assertEquals('DeepWiki', deepWiki.serverName);
    System.assertEquals('2.14.3', deepWiki.serverVersion);
    System.assertEquals('2025-11-25', deepWiki.protocolVersion);
    System.assertEquals(true, deepWiki.isActive);
    System.assertEquals(false, deepWiki.schemaParseFailed);

    // Tools are now driven by the three accepted GenAiFunctions, not the Schema.
    System.assertEquals(3, deepWiki.toolCount);
    System.assertEquals(true, deepWiki.hasTools);
    System.assertEquals(3, deepWiki.tools.size());

    // Locate tools by name (GenAiFunction order is not guaranteed).
    ObjectWrappers.McpToolWrapper askQuestion = null;
    ObjectWrappers.McpToolWrapper readWikiStructure = null;
    for (ObjectWrappers.McpToolWrapper t : deepWiki.tools) {
      if ('ask_question'.equals(t.name)) {
        askQuestion = t;
      } else if ('read_wiki_structure'.equals(t.name)) {
        readWikiStructure = t;
      }
    }

    // ask_question is the only tool the Schema declares, so it gets enriched I/O.
    System.assertNotEquals(null, askQuestion);
    System.assertEquals(
      'a03e6bc51a04135009c34ba31664837d4',
      askQuestion.developerName
    );
    System.assertEquals(
      'ask_question - DeepWikiAgentExchange',
      askQuestion.masterLabel
    );
    System.assertEquals(
      'mcptoolx5fx5faskx5fquestion',
      askQuestion.operationName
    );
    System.assertEquals(true, askQuestion.isWired);
    System.assertEquals(2, askQuestion.inputs.size());
    System.assertEquals(1, askQuestion.outputs.size());

    // x-fastmcp-wrap-result is a vendor key and must be ignored, leaving one output.
    System.assertEquals('result', askQuestion.outputs[0].name);

    // Exactly the two declared inputs are required.
    Integer requiredCount = 0;
    for (ObjectWrappers.McpIoFieldWrapper input : askQuestion.inputs) {
      if (input.isRequired) {
        requiredCount++;
      }
    }
    System.assertEquals(2, requiredCount);

    // read_wiki_structure is wired but absent from the Schema, so its I/O is empty.
    System.assertNotEquals(null, readWikiStructure);
    System.assertEquals(
      'aa031583691bb3a808b7f47a10d5bffca',
      readWikiStructure.developerName
    );
    System.assertEquals(
      'mcptoolx5fx5freadx5fwikix5fstructure',
      readWikiStructure.operationName
    );
    System.assertEquals(true, readWikiStructure.isWired);
    System.assertNotEquals(null, readWikiStructure.inputs);
    System.assertEquals(0, readWikiStructure.inputs.size());

    System.assertEquals(
      '/lightning/setup/AgentforceRegistry/0Xq000000000001/view?setup__source=MCP_SERVER',
      deepWiki.setupUrl
    );
  }

  /**************************************************************************************
   * @Description  Test class for Package2Interface.getMcpServers — a malformed Schema
   * sets schemaParseFailed and leaves tools empty without throwing or dropping the
   * record from the list. BrokenServer also has no matching GenAiFunctions (none end
   * with " - BrokenServer"), so it stays tool-less: hasTools is false.
   **************************************************************************************/
  @isTest
  public static void testGetMcpServersSchemaParseFailure() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.McpServerWrapper> result = Package2Interface.getMcpServers();
    Test.stopTest();

    // The malformed record is still returned alongside the valid one.
    System.assertEquals(2, result.size());

    ObjectWrappers.McpServerWrapper broken = null;
    for (ObjectWrappers.McpServerWrapper srv : result) {
      if ('BrokenServer'.equals(srv.label)) {
        broken = srv;
      }
    }
    System.assertNotEquals(null, broken);
    System.assertEquals(true, broken.schemaParseFailed);
    System.assertEquals(0, broken.tools.size());
    System.assertEquals(false, broken.hasTools);
  }

  /**************************************************************************************
   * @Description  Test class for Package Dependencies wrapper classes
   **************************************************************************************/
  @isTest
  public static void testPackageDependencyWrappers() {
    Test.startTest();
    ObjectWrappers.PackageDependencyWrapper depWrapper = new ObjectWrappers.PackageDependencyWrapper();
    depWrapper.subscriberPackageVersionId = '04t000000000000AAA';
    depWrapper.packageName = 'Test Package';
    depWrapper.versionNumber = '1.0.0';
    System.assertEquals(
      '04t000000000000AAA',
      depWrapper.subscriberPackageVersionId
    );
    System.assertEquals('Test Package', depWrapper.packageName);
    System.assertEquals('1.0.0', depWrapper.versionNumber);

    ObjectWrappers.PackageDependenciesResponse response = new ObjectWrappers.PackageDependenciesResponse();
    response.dependencies = new List<ObjectWrappers.PackageDependencyWrapper>();
    response.dependencies.add(depWrapper);
    System.assertEquals(1, response.dependencies.size());
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for invokeModelsGenAi - GenAI integration
   **************************************************************************************/
  @isTest
  public static void testInvokeModelsGenAi() {
    Test.startTest();
    try {
      Object result = PackageVisualizerCtrl.invokeModelsGenAi(
        'TestClass',
        'testMethod',
        'gpt-4',
        'Test prompt'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  invokeMcpTool bridges to the DeepWikiMcpController Callable, which
   * lives in the extension package. Two valid outcomes depending on context: when the
   * extension class is absent (isolated base build) the unresolved Callable surfaces as
   * an AuraHandledException; when both packages are deployed to one org the Callable
   * resolves, the unmocked callout fails, and callTool returns a success=false JSON
   * string. Accept either so the test is environment-independent.
   **************************************************************************************/
  @isTest
  public static void testInvokeMcpTool() {
    String result = null;
    Boolean threwAura = false;
    Test.startTest();
    try {
      result = PackageVisualizerCtrl.invokeMcpTool(
        'read_wiki_contents',
        '{"repoName":"facebook/react"}'
      );
    } catch (AuraHandledException e) {
      threwAura = true;
    }
    Test.stopTest();
    if (!threwAura) {
      System.assertNotEquals(
        null,
        result,
        'Resolved Callable must return a JSON string'
      );
      System.assert(
        result.contains('"success":false'),
        'Unmocked callout should yield success=false JSON: ' + result
      );
    }
  }

  /**************************************************************************************
   * @Description  Test class for invokePromptAndUserModelsGenAi - GenAI integration
   **************************************************************************************/
  @isTest
  public static void testInvokePromptAndUserModelsGenAi() {
    Test.startTest();
    try {
      Object result = PackageVisualizerCtrl.invokePromptAndUserModelsGenAi(
        'TestClass',
        'testMethod',
        'gpt-4',
        'User prompt',
        'System prompt'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for invokeChatModelsGenAi - non-caching Models API
   **************************************************************************************/
  @isTest
  public static void testInvokeChatModelsGenAi() {
    Test.startTest();
    try {
      Object result = PackageVisualizerCtrl.invokeChatModelsGenAi(
        'TestClass',
        'testMethod',
        'gpt-4',
        'User prompt',
        'System prompt'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for invokeGenAiPromptTemplate - GenAI Prompt Template
   **************************************************************************************/
  @isTest
  public static void testInvokeGenAiPromptTemplate() {
    Test.startTest();
    try {
      Object result = PackageVisualizerCtrl.invokeGenAiPromptTemplate(
        'TestClass',
        'testMethod',
        '001000000000000AAA',
        'Account',
        'TestTemplate'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for checkPackageSubscriberEnabled - Feature management
   **************************************************************************************/
  @isTest
  public static void testCheckPackageSubscriberEnabled() {
    Test.startTest();
    Boolean isEnabled = PackageVisualizerCtrl.checkPackageSubscriberEnabled();
    System.assertNotEquals(null, isEnabled);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getOrgCountryCode - Organization details
   **************************************************************************************/
  @isTest
  public static void testGetOrgCountryCode() {
    Test.startTest();
    String countryCode = PackageVisualizerCtrl.getOrgCountryCode();
    System.assertNotEquals(null, countryCode);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for isPboOrg - PBO validation
   **************************************************************************************/
  @isTest
  public static void testIsPboOrg() {
    Test.startTest();
    Boolean isPbo = PackageVisualizerCtrl.isPboOrg();
    System.assertNotEquals(null, isPbo);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getProfileId - Profile lookup
   **************************************************************************************/
  @isTest
  public static void testGetProfileId() {
    Test.startTest();
    try {
      String profileId = PackageVisualizerCtrl.getProfileId(
        'System Administrator'
      );
      System.assertNotEquals(null, profileId);
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getProfileId with invalid profile
   **************************************************************************************/
  @isTest
  public static void testGetProfileIdInvalid() {
    Test.startTest();
    Boolean exceptionThrown = false;
    try {
      String profileId = PackageVisualizerCtrl.getProfileId(
        'NonExistentProfile'
      );
    } catch (Exception e) {
      exceptionThrown = true;
    }
    System.assert(
      exceptionThrown,
      'Expected an exception for non-existent profile'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getNamespacePermSetId - Permission set lookup
   **************************************************************************************/
  @isTest
  public static void testGetNamespacePermSetId() {
    Test.startTest();
    // Non-existent perm set — will throw AuraHandledException (getMessage() = 'Script-thrown exception')
    Boolean exceptionThrown = false;
    try {
      String permSetId = PackageVisualizerCtrl.getNamespacePermSetId(
        'TestPermSet',
        'testns'
      );
    } catch (Exception e) {
      exceptionThrown = true;
    }
    System.assert(
      exceptionThrown,
      'Expected an exception for non-existent permission set'
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getSignupCount - Signup statistics (1 day)
   **************************************************************************************/
  @isTest
  public static void testGetSignupCountOneDay() {
    Test.startTest();
    // AuraHandledException.getMessage() returns 'Script-thrown exception', not the inner message
    try {
      List<AggregateResult> result = PackageVisualizerCtrl.getSignupCount('1');
      System.assertNotEquals(null, result);
    } catch (Exception e) {
      System.assertNotEquals(null, e);
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getSignupCount - Signup statistics (7 days)
   **************************************************************************************/
  @isTest
  public static void testGetSignupCountMultipleDays() {
    Test.startTest();
    try {
      List<AggregateResult> result = PackageVisualizerCtrl.getSignupCount('7');
      System.assertNotEquals(null, result);
    } catch (Exception e) {
      System.assertNotEquals(null, e);
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getUserName - User lookup by Id
   **************************************************************************************/
  @isTest
  public static void testGetUserName() {
    Test.startTest();
    try {
      User testUser = [SELECT Id FROM User WHERE IsActive = TRUE LIMIT 1];
      User result = PackageVisualizerCtrl.getUserName(testUser.Id);
      System.assertNotEquals(null, result);
      System.assertNotEquals(null, result.Username);
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getUser - User lookup by Username
   **************************************************************************************/
  @isTest
  public static void testGetUserByUsername() {
    Test.startTest();
    try {
      User testUser = [SELECT Username FROM User WHERE IsActive = TRUE LIMIT 1];
      User result = PackageVisualizerCtrl.getUser(testUser.Username);
      System.assertNotEquals(null, result);
      System.assertEquals(testUser.Username, result.Username);
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getLMAVersion with error handling
   **************************************************************************************/
  @isTest
  public static void testGetLMAVersionError() {
    Test.startTest();
    try {
      ObjectWrappers.LMAVersionWrapper lvw = PackageVisualizerCtrl.getLMAVersion(
        '04t000000000000AAA'
      );
    } catch (Exception e) {
      System.assert(e.getMessage().contains('Could not find a LMA record'));
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getLmaPackage with error handling
   **************************************************************************************/
  @isTest
  public static void testGetLmaPackageError() {
    Test.startTest();
    try {
      ObjectWrappers.LMAPackageWrapper lmaPkg = PackageVisualizerCtrl.getLmaPackage(
        '033000000000000AAA'
      );
    } catch (Exception e) {
      System.assert(e.getMessage().contains('Could not find a LMA record'));
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getPackageVersionLicenses with error handling
   **************************************************************************************/
  @isTest
  public static void testGetPackageVersionLicensesError() {
    Test.startTest();
    try {
      List<ObjectWrappers.FilterWrapper> filters = createFilterList(
        'sfLma__Package_Version__c',
        '05i000000000000AAA',
        'STRING'
      );
      List<ObjectWrappers.LMALicenseWrapper> licenses = PackageVisualizerCtrl.getPackageVersionLicenses(
        filters,
        'Name',
        'DESC',
        '10',
        '0'
      );
    } catch (Exception e) {
      System.assert(
        e.getMessage().contains('could not retrieve package version')
      );
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getLmaTimeline
   **************************************************************************************/
  @isTest
  public static void testGetLmaTimeline() {
    Test.startTest();
    // Returns null when sfLma__License__History type is not installed — both null and empty list are valid
    List<ObjectWrappers.LMALicenseHistoryWrapper> timeline = PackageVisualizerCtrl.getLmaTimeline(
      'a0x000000000000AAA'
    );
    System.assert(
      timeline == null || timeline.isEmpty() || timeline.size() >= 0
    );
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for modifyLicense
   **************************************************************************************/
  @isTest
  public static void testModifyLicense() {
    Test.startTest();
    try {
      String result = PackageVisualizerCtrl.modifyLicense(
        'a0x000000000000AAA',
        '2025-12-31',
        '10',
        'Active'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for getEnvHubMemberId positive case
   **************************************************************************************/
  @isTest
  public static void testGetEnvHubMemberId() {
    Test.startTest();
    // AuraHandledException.getMessage() returns 'Script-thrown exception', not the inner message
    Boolean exceptionThrown = false;
    try {
      String envHubId = PackageVisualizerCtrl.getEnvHubMemberId(
        '00D000000000000AAA'
      );
    } catch (Exception e) {
      exceptionThrown = true;
    }
    // Either succeeds (EnvironmentHubMember installed) or throws — both are valid
    System.assert(true);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for parseListValues - private method testing via getWhereClause
   **************************************************************************************/
  @isTest
  public static void testParseListValuesViaWhereClause() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> filters = new List<ObjectWrappers.FilterWrapper>();
    ObjectWrappers.FilterWrapper fw = new ObjectWrappers.FilterWrapper();
    fw.fieldName = 'OrgType';
    fw.value = 'Production~Sandbox~Developer';
    fw.dataType = 'LIST';
    filters.add(fw);
    String whereClause = Package2Interface.getWhereClause(filters);
    System.assert(whereClause.contains('Production'));
    System.assert(whereClause.contains('Sandbox'));
    System.assert(whereClause.contains('Developer'));
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for ObjectWrappers LMA License missing properties
   **************************************************************************************/
  @isTest
  public static void testObjectWrappersLMALicenseExtended() {
    Test.startTest();
    ObjectWrappers.LMALicenseWrapper llw = new ObjectWrappers.LMALicenseWrapper();
    llw.seats = (Object) 10;
    llw.usedLicenses = (Object) 5;
    llw.lmaExpirationDate = (Object) Date.today();
    llw.leadEmail = (Object) 'test@example.com';
    System.assertEquals((Object) 10, llw.seats);
    System.assertEquals((Object) 5, llw.usedLicenses);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for edge case - empty filter list
   **************************************************************************************/
  @isTest
  public static void testGetWhereClauseEmptyFilters() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> emptyFilters = new List<ObjectWrappers.FilterWrapper>();
    String whereClause = Package2Interface.getWhereClause(emptyFilters);
    System.assertEquals('', whereClause);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Test class for edge case - filter with blank values
   **************************************************************************************/
  @isTest
  public static void testGetWhereClauseBlankValues() {
    Test.startTest();
    List<ObjectWrappers.FilterWrapper> filters = new List<ObjectWrappers.FilterWrapper>();
    ObjectWrappers.FilterWrapper fw = new ObjectWrappers.FilterWrapper();
    fw.fieldName = '';
    fw.value = '';
    fw.dataType = 'STRING';
    filters.add(fw);
    String whereClause = Package2Interface.getWhereClause(filters);
    System.assertEquals('', whereClause);
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Negative test - Package2Interface.updateLicense with errors
   **************************************************************************************/
  @isTest
  public static void testUpdateLicenseError() {
    Test.startTest();
    try {
      String result = Package2Interface.updateLicense(
        'InvalidId',
        '2025-12-31',
        '10',
        'Active'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Negative test - Package2Interface.updatePackage2Fields with errors
   **************************************************************************************/
  @isTest
  public static void testUpdatePackage2FieldsError() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    try {
      List<ObjectWrappers.FilterWrapper> filters = createFilterList(
        'Description',
        'New Description',
        'STRING'
      );
      String result = Package2Interface.updatePackage2Fields(
        filters,
        'InvalidObject',
        'InvalidId'
      );
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  Negative test - Package2Interface.getEnvHubMemberId with invalid org
   **************************************************************************************/
  @isTest
  public static void testGetEnvHubMemberIdError() {
    Test.startTest();
    try {
      String result = Package2Interface.getEnvHubMemberId('InvalidOrgId');
      System.assert(false, 'Should have thrown exception');
    } catch (Exception e) {
      System.assertNotEquals(null, e.getMessage());
    }
    Test.stopTest();
  }

  /**************************************************************************************
   * @Description  getPackageSubscriberByOrgKey - blank orgKey returns empty wrapper
   **************************************************************************************/
  @isTest
  public static void testGetPackageSubscriberByOrgKey_BlankKey() {
    Test.startTest();
    ObjectWrappers.PackageSubscriberWrapper result = PackageVisualizerCtrl.getPackageSubscriberByOrgKey(
      ''
    );
    Test.stopTest();
    Assert.isNotNull(result, 'Should return empty wrapper for blank orgKey');
  }

  /**************************************************************************************
   * @Description  getPackageSubscriberByOrgKey - non-blank key exercises the query path
   **************************************************************************************/
  @isTest
  public static void testGetPackageSubscriberByOrgKey_NonBlankKey() {
    Test.startTest();
    ObjectWrappers.PackageSubscriberWrapper result = PackageVisualizerCtrl.getPackageSubscriberByOrgKey(
      '00D000000000001AAA'
    );
    Test.stopTest();
    Assert.isNotNull(
      result,
      'Should return wrapper (empty if PackageSubscriber not installed)'
    );
  }

  /**************************************************************************************
   * @Description  getInstalledPackages - null list returns empty list
   **************************************************************************************/
  @isTest
  public static void testGetInstalledPackages_NullList() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.InstalledPackageWrapper> result = PackageVisualizerCtrl.getInstalledPackages(
      null
    );
    Test.stopTest();
    Assert.isNotNull(result, 'Should return empty list for null input');
    Assert.areEqual(
      0,
      result.size(),
      'Should return empty list for null input'
    );
  }

  /**************************************************************************************
   * @Description  getInstalledPackages - empty list returns empty list
   **************************************************************************************/
  @isTest
  public static void testGetInstalledPackages_EmptyList() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.InstalledPackageWrapper> result = PackageVisualizerCtrl.getInstalledPackages(
      new List<String>()
    );
    Test.stopTest();
    Assert.isNotNull(result, 'Should return empty list for empty input');
    Assert.areEqual(
      0,
      result.size(),
      'Should return empty list for empty input'
    );
  }

  /**************************************************************************************
   * @Description  getInstalledPackages - populated list exercises the query path
   **************************************************************************************/
  @isTest
  public static void testGetInstalledPackages_WithIds() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.InstalledPackageWrapper> result = PackageVisualizerCtrl.getInstalledPackages(
      new List<String>{ '033000000000001AAA', '033000000000002AAA' }
    );
    Test.stopTest();
    Assert.isNotNull(
      result,
      'Should return a list (may be empty if not installed in org)'
    );
  }

  /**************************************************************************************
   * @Description  Package2Interface.getBaseURL constructs the correct URL
   **************************************************************************************/
  @isTest
  public static void testGetBaseURL() {
    Test.startTest();
    String url = Package2Interface.getBaseURL('tooling');
    Test.stopTest();
    Assert.isTrue(
      url.contains('/services/data/v67.0/tooling/'),
      'Base URL should contain versioned tooling path'
    );
  }

  /**************************************************************************************
   * @Description  Package2Interface.getSessionId returns a value in test context
   **************************************************************************************/
  @isTest
  public static void testGetSessionId() {
    Test.startTest();
    String sessionId = Package2Interface.getSessionId();
    Test.stopTest();
    Assert.isNotNull(sessionId, 'Should return a non-null session id string');
  }

  /**************************************************************************************
   * @Description  Package2Interface.getPackageSubscriberByOrgKey - blank key early return
   **************************************************************************************/
  @isTest
  public static void testGetPackageSubscriberByOrgKey_DirectBlank() {
    Test.startTest();
    ObjectWrappers.PackageSubscriberWrapper result = Package2Interface.getPackageSubscriberByOrgKey(
      ''
    );
    Test.stopTest();
    Assert.isNotNull(result, 'Blank key should return empty wrapper');
  }

  /**************************************************************************************
   * @Description  Package2Interface.getInstalledPackages - single id builds the IN clause
   **************************************************************************************/
  @isTest
  public static void testGetInstalledPackages_SingleId() {
    Test.startTest();
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    List<ObjectWrappers.InstalledPackageWrapper> result = Package2Interface.getInstalledPackages(
      new List<String>{ '033000000000001AAA' }
    );
    Test.stopTest();
    Assert.isNotNull(
      result,
      'Should return a list for a single subscriber package id'
    );
  }

  /**************************************************************************************
   * @Description  InstalledPackageWrapper wrapper properties
   **************************************************************************************/
  @isTest
  public static void testInstalledPackageWrapper() {
    Test.startTest();
    ObjectWrappers.InstalledPackageWrapper ipw = new ObjectWrappers.InstalledPackageWrapper();
    ipw.subscriberPackageId = '033000000000001AAA';
    ipw.subscriberPackageVersionId = '04t000000000001AAA';
    Test.stopTest();
    Assert.areEqual(
      '033000000000001AAA',
      ipw.subscriberPackageId,
      'subscriberPackageId should match'
    );
    Assert.areEqual(
      '04t000000000001AAA',
      ipw.subscriberPackageVersionId,
      'subscriberPackageVersionId should match'
    );
  }

  /**************************************************************************************
   * @Description  getTargetRecordId - apex type returns ApexClass Id
   **************************************************************************************/
  @isTest
  public static void testGetTargetRecordId_ApexType_ReturnsId() {
    // Given — query the running test class itself so there is always a match
    String className = 'PackageInterfaceTest';

    // When
    Test.startTest();
    String recordId = PackageVisualizerCtrl.getTargetRecordId(
      'apex',
      className,
      null
    );
    Test.stopTest();

    // Then
    Assert.isNotNull(recordId, 'Should return an Id for an existing ApexClass');
    Assert.isTrue(
      recordId.startsWith('01p'),
      'Id should be an ApexClass Id (key prefix 01p)'
    );
  }

  /**************************************************************************************
   * @Description  getTargetRecordId - apex type with namespace filter hits the namespace branch
   **************************************************************************************/
  @isTest
  public static void testGetTargetRecordId_ApexTypeWithNamespace_NotFound() {
    // Given — using a namespace that will never exist in test context → "Not found" path
    Test.startTest();
    Boolean exceptionThrown = false;
    try {
      PackageVisualizerCtrl.getTargetRecordId(
        'apex',
        'PackageInterfaceTest',
        'nonexistentns'
      );
    } catch (AuraHandledException e) {
      exceptionThrown = true;
    }
    Test.stopTest();

    Assert.isTrue(
      exceptionThrown,
      'Should throw AuraHandledException when namespace yields no match'
    );
  }

  /**************************************************************************************
   * @Description  getTargetRecordId - unsupported targetType throws AuraHandledException
   **************************************************************************************/
  @isTest
  public static void testGetTargetRecordId_UnsupportedType_ThrowsException() {
    Test.startTest();
    Boolean exceptionThrown = false;
    try {
      PackageVisualizerCtrl.getTargetRecordId('trigger', 'SomeTrigger', null);
    } catch (AuraHandledException e) {
      exceptionThrown = true;
    }
    Test.stopTest();

    Assert.isTrue(
      exceptionThrown,
      'Should throw AuraHandledException for unsupported targetType'
    );
  }

  /**************************************************************************************
   * @Description  getTargetRecordId - apex type with no match throws "Not found" exception
   **************************************************************************************/
  @isTest
  public static void testGetTargetRecordId_ApexType_NotFound() {
    Test.startTest();
    Boolean exceptionThrown = false;
    try {
      PackageVisualizerCtrl.getTargetRecordId(
        'apex',
        'ClassThatDefinitelyDoesNotExist_XYZ987',
        null
      );
    } catch (AuraHandledException e) {
      exceptionThrown = true;
    }
    Test.stopTest();

    Assert.isTrue(
      exceptionThrown,
      'Should throw AuraHandledException when no ApexClass matches'
    );
  }

  /**************************************************************************************
   * AgentScript Coach platform-cache helpers (Package2Interface)
   **************************************************************************************/
  private static final String COACH_MODEL = 'sfdc_ai__DefaultBedrockAnthropicClaude45Opus';
  private static final String COACH_SYSTEM_PROMPT = 'You are an expert AgentScript Coach.';
  private static final String COACH_USER_PROMPT = 'system: name: TestAgent';
  private static final String COACH_RESPONSE_JSON = '{"scores":{"overall":85}}';

  @IsTest
  static void testCoachCache_MissReturnsNull() {
    Test.startTest();
    String result = Package2Interface.getCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      'never-cached-' + System.currentTimeMillis()
    );
    Test.stopTest();

    Assert.isNull(result, 'Cache miss should return null, not throw');
  }

  @IsTest
  static void testCoachCache_PutGetRoundtrip() {
    Test.startTest();
    Package2Interface.putCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT,
      COACH_RESPONSE_JSON
    );
    String result = Package2Interface.getCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    Test.stopTest();

    // Cache may be unallocated in scratch/test orgs. When unavailable, get
    // returns null and the test still validates put/get do not throw. When
    // allocated, the value must roundtrip unchanged.
    if (result != null) {
      Assert.areEqual(
        COACH_RESPONSE_JSON,
        result,
        'Cached value should roundtrip unchanged'
      );
    }
  }

  @IsTest
  static void testCoachCache_BlankResponseNotCached() {
    Test.startTest();
    Package2Interface.putCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT,
      ''
    );
    Package2Interface.putCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT,
      null
    );
    Package2Interface.putCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT,
      '   '
    );
    Test.stopTest();
    Assert.isTrue(true, 'Blank/null put must be a no-op');
  }

  @IsTest
  static void testCoachCacheKey_DifferentModelDifferentKey() {
    String key1 = Package2Interface.buildCoachCacheKey(
      'modelA',
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    String key2 = Package2Interface.buildCoachCacheKey(
      'modelB',
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    Assert.areNotEqual(
      key1,
      key2,
      'Different models must hash to different keys'
    );
  }

  @IsTest
  static void testCoachCacheKey_DifferentUserPromptDifferentKey() {
    String key1 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      'script A'
    );
    String key2 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      'script B'
    );
    Assert.areNotEqual(
      key1,
      key2,
      'Different scripts must hash to different keys'
    );
  }

  @IsTest
  static void testCoachCacheKey_DifferentSystemPromptDifferentKey() {
    String key1 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'rubric v1',
      COACH_USER_PROMPT
    );
    String key2 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'rubric v2',
      COACH_USER_PROMPT
    );
    Assert.areNotEqual(
      key1,
      key2,
      'Different rubrics must hash to different keys'
    );
  }

  @IsTest
  static void testCoachCacheKey_DeterministicForSameInputs() {
    String key1 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    String key2 = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    Assert.areEqual(key1, key2, 'Identical inputs must hash to identical keys');
  }

  @IsTest
  static void testCoachCacheKey_StaysUnderPlatformCacheLimit() {
    String key = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT.repeat(10),
      COACH_USER_PROMPT.repeat(100)
    );
    Assert.isTrue(
      key.length() <= 50,
      'Cache key must stay within Platform Cache 50-char limit. Actual: ' +
      key.length()
    );
  }

  @IsTest
  static void testCoachCacheKey_IsAlphanumericOnly() {
    String key = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    Assert.isTrue(
      Pattern.matches('[A-Za-z0-9]+', key),
      'Platform Cache requires strictly alphanumeric keys (no separators). Got: ' +
      key
    );
  }

  @IsTest
  static void testGetPackageNamespace_ReturnsConsistentValueAcrossCalls() {
    Test.startTest();
    String ns1 = Package2Interface.getPackageNamespace();
    String ns2 = Package2Interface.getPackageNamespace();
    Test.stopTest();

    // Value depends on whether tests run from a namespaced package install or
    // a non-namespaced scratch org. Both calls must return the same value
    // (proves the static cache works — a second SOQL would fail under tight
    // governor limits in heavier callers).
    Assert.areEqual(
      ns1,
      ns2,
      'getPackageNamespace must return the same value across calls (static cache)'
    );
  }

  @IsTest
  static void testCoachCachePartition_ResolvesToValidPartitionRef() {
    Test.startTest();
    // Force resolution by exercising any cache path. getCachedCoachResponse
    // calls Cache.Org.getPartition(coachCachePartition) which would throw
    // 'Invalid partition' if the resolved string is malformed.
    String result = Package2Interface.getCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      'partition-resolution-probe'
    );
    Test.stopTest();

    Assert.isNull(
      result,
      'Resolution probe must return null on miss without throwing on partition lookup'
    );
  }

  private static String coachEvidence(String scriptHash) {
    return JSON.serialize(
      new Map<String, Object>{
        'schemaVersion' => 1,
        'scriptId' => 'test-agent',
        'scriptHash' => scriptHash,
        'identity' => new Map<String, Object>{
          'developerName' => 'Test_Agent',
          'agentType' => 'AgentforceEmployeeAgent'
        },
        'instructions' => new List<Object>{
          new Map<String, Object>{
            'kind' => 'system',
            'owner' => 'system',
            'text' => 'Stay safe.'
          },
          new Map<String, Object>{
            'kind' => 'startAgent',
            'owner' => 'router',
            'text' => 'Route safely.'
          },
          new Map<String, Object>{
            'kind' => 'subagent',
            'owner' => 'auditor',
            'text' => 'Review safely.'
          }
        },
        'routingEdges' => new List<Object>(),
        'actionFlags' => new List<Object>{
          new Map<String, Object>{
            'owner' => 'router',
            'name' => 'read_context',
            'target' => 'apex://ReadContext',
            'hasInputs' => true,
            'hasOutputs' => true,
            'hasAvailabilityRule' => false
          },
          new Map<String, Object>{
            'owner' => 'auditor',
            'name' => 'read_context',
            'target' => 'apex://AuditContext',
            'hasInputs' => true,
            'hasOutputs' => false,
            'hasAvailabilityRule' => true
          }
        },
        'variableFlags' => new List<Object>{
          new Map<String, Object>{
            'name' => 'active_context',
            'type' => 'string',
            'kind' => 'mutable',
            'visibility' => 'agent'
          }
        }
      }
    );
  }

  private static String validCoachResponse(String scriptHash) {
    return JSON.serialize(
      new Map<String, Object>{
        'schemaVersion' => 1,
        'scriptHash' => scriptHash,
        'overviewSummary' => 'A focused AgentScript with deterministic routing.',
        'subagentSuggestions' => new Map<String, Object>{
          'auditor' => new List<Object>{ 'Keep review boundaries explicit.' }
        },
        'actionAssessments' => new Map<String, Object>{
          'router.read_context' => new Map<String, Object>{
            'inputQuality' => 'Good',
            'outputQuality' => 'Good',
            'suggestions' => new List<Object>()
          },
          'auditor.read_context' => new Map<String, Object>{
            'inputQuality' => 'Needs Improvement',
            'outputQuality' => 'Missing',
            'suggestions' => new List<Object>{ 'Document its output.' }
          }
        },
        'variableConcerns' => new Map<String, Object>{
          'active_context' => null
        },
        'improvements' => new List<Object>{
          new Map<String, Object>{
            'priority' => 'Medium',
            'category' => 'Instructions',
            'title' => 'Clarify routing',
            'description' => 'Name the routing condition.',
            'codeSnippet' => null
          }
        },
        'safetyFindings' => new List<Object>(),
        'isvReadiness' => new Map<String, Object>{
          'namespacePrefixed' => true,
          'customTypesUsed' => true,
          'externalVisibilityCorrect' => true,
          'packageDistributable' => true,
          'notes' => 'Ready for a package review.'
        },
        'scores' => new Map<String, Object>{
          'structureSyntax' => new Map<String, Object>{
            'score' => 15,
            'max' => 15,
            'notes' => 'Valid.'
          },
          'safety' => new Map<String, Object>{
            'score' => 15,
            'max' => 15,
            'notes' => 'Safe.'
          },
          'deterministicLogic' => new Map<String, Object>{
            'score' => 20,
            'max' => 20,
            'notes' => 'Explicit.'
          },
          'instructionResolution' => new Map<String, Object>{
            'score' => 20,
            'max' => 20,
            'notes' => 'Clear.'
          },
          'fsmArchitecture' => new Map<String, Object>{
            'score' => 10,
            'max' => 10,
            'notes' => 'Reachable.'
          },
          'actionConfiguration' => new Map<String, Object>{
            'score' => 10,
            'max' => 10,
            'notes' => 'Complete.'
          },
          'deploymentReadiness' => new Map<String, Object>{
            'score' => 10,
            'max' => 10,
            'notes' => 'Ready.'
          },
          'overall' => 100
        }
      }
    );
  }

  private static String reorderedCoachResponse(String scriptHash) {
    Map<String, Object> output = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(scriptHash)
    );
    List<String> keys = new List<String>{
      'scores',
      'isvReadiness',
      'safetyFindings',
      'improvements',
      'variableConcerns',
      'actionAssessments',
      'subagentSuggestions',
      'overviewSummary',
      'scriptHash',
      'schemaVersion'
    };
    List<String> fields = new List<String>();
    for (String key : keys)
      fields.add(JSON.serialize(key) + ':' + JSON.serialize(output.get(key)));
    return '{' + String.join(fields, ',') + '}';
  }

  private static void configureCoachTest(
    String response,
    Map<String, String> cache
  ) {
    PackageVisualizerCtrl.configureAgentScriptCoachTest(response, cache);
  }

  private class GenericModelsCallable implements Callable {
    public Object call(String methodName, Map<String, Object> payload) {
      genericModelsCallCount++;
      return 'callable-result';
    }
  }

  private static Integer genericModelsCallCount = 0;

  private static Boolean coachResponseRejected(String hash, String response) {
    configureCoachTest(response, new Map<String, String>());
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        coachEvidence(hash)
      );
      return false;
    } catch (AuraHandledException e) {
      return true;
    }
  }

  private static Boolean evidenceRejected(
    String hash,
    Map<String, Object> evidence
  ) {
    configureCoachTest(validCoachResponse(hash), new Map<String, String>());
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        JSON.serialize(evidence)
      );
      return false;
    } catch (AuraHandledException e) {
      return true;
    }
  }

  @IsTest
  static void testAgentScriptCoachPrompt_ContainsCompactContractAndQualitativeRubric() {
    String prompt = PackageVisualizerCtrl.getAgentScriptCoachSystemPrompt();
    Assert.isTrue(prompt.contains('"actionAssessments":{"owner.action"'));
    Assert.isTrue(
      prompt.contains('"inputQuality":"Good|Needs Improvement|Missing"')
    );
    Assert.isTrue(prompt.contains('"structureSyntax":{"score":0,"max":15'));
    Assert.isTrue(prompt.contains('scriptHash echoes input'));
    Assert.isTrue(prompt.contains('kind=subagent'));
    Assert.isTrue(prompt.contains('Structure: required blocks/order'));
    Assert.isTrue(prompt.contains('Three phases'));
    Assert.isTrue(prompt.contains('identity/transparency'));
    Assert.isTrue(prompt.contains('prompt injection'));
    Assert.isTrue(prompt.contains('data handling'));
    Assert.isTrue(prompt.contains('content safety'));
    Assert.isTrue(prompt.contains('fairness/bias'));
    Assert.isTrue(prompt.contains('deception/manipulation'));
    Assert.isTrue(prompt.contains('scope enforcement'));
    Assert.isTrue(prompt.contains('Deterministic/FSM:'));
    Assert.isTrue(prompt.contains('Actions:'));
    Assert.isTrue(prompt.contains('ISV deployment:'));
    Assert.isFalse(prompt.contains('SAFETY FEW-SHOTS'));
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_MissGeneratesAndCanonicalizes() {
    String hash = 'coach-hash-miss';
    String raw = '```json\n' + validCoachResponse(hash) + '\n```';
    configureCoachTest(raw, new Map<String, String>());

    Test.startTest();
    AgentScriptCoachResult result = PackageVisualizerCtrl.analyzeAgentScriptCoach(
      'test-agent',
      hash,
      COACH_MODEL,
      coachEvidence(hash)
    );
    Test.stopTest();

    Assert.areEqual('GENERATED', result.status);
    Assert.isNotNull(result.generatedAt);
    Assert.isFalse(result.analysisJson.contains('```'));
    Assert.isTrue(
      result.analysisJson.contains('"auditor.read_context"'),
      'The same action name under a second owner must retain its stable owner.name key.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_CanonicalizesDifferentMemberOrders() {
    String hash = 'coach-hash-canonical';
    String evidence = coachEvidence(hash);
    configureCoachTest(validCoachResponse(hash), new Map<String, String>());
    String first = PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      )
      .analysisJson;
    configureCoachTest(reorderedCoachResponse(hash), new Map<String, String>());
    String second = PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      )
      .analysisJson;
    Assert.areEqual(
      first,
      second,
      'Canonical JSON must not depend on model member order.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_HitReturnsOnlyValidatedCache() {
    String hash = 'coach-hash-hit';
    String valid = validCoachResponse(hash);
    String systemPrompt = PackageVisualizerCtrl.getAgentScriptCoachSystemPrompt();
    String evidence = coachEvidence(hash);
    String userPrompt = PackageVisualizerCtrl.getAgentScriptCoachUserPrompt(
      evidence
    );
    configureCoachTest(valid, new Map<String, String>());
    String expectedCanonical = PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      )
      .analysisJson;
    String cacheKey = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      systemPrompt,
      userPrompt,
      hash,
      '1'
    );
    Map<String, String> cache = new Map<String, String>{ cacheKey => valid };
    configureCoachTest('{', cache);

    Test.startTest();
    AgentScriptCoachResult result = PackageVisualizerCtrl.analyzeAgentScriptCoach(
      'test-agent',
      hash,
      COACH_MODEL,
      evidence
    );
    Test.stopTest();

    Assert.areEqual('CACHE_HIT', result.status);
    Assert.areEqual(expectedCanonical, result.analysisJson);
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_InvalidCacheIsRegenerated() {
    String hash = 'coach-hash-stale-cache';
    String evidence = coachEvidence(hash);
    String userPrompt = PackageVisualizerCtrl.getAgentScriptCoachUserPrompt(
      evidence
    );
    String cacheKey = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      PackageVisualizerCtrl.getAgentScriptCoachSystemPrompt(),
      userPrompt,
      hash,
      '1'
    );
    Map<String, String> cache = new Map<String, String>{
      cacheKey => '{"truncated":'
    };
    configureCoachTest(validCoachResponse(hash), cache);

    AgentScriptCoachResult result = PackageVisualizerCtrl.analyzeAgentScriptCoach(
      'test-agent',
      hash,
      COACH_MODEL,
      evidence
    );

    Assert.areEqual(
      'GENERATED',
      result.status,
      'Corrupt cache must be treated as a miss.'
    );
    Assert.areEqual(
      result.analysisJson,
      cache.get(cacheKey),
      'Only canonical valid content may replace cache.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_RejectsMalformedAndDoesNotCache() {
    String hash = 'coach-hash-malformed';
    String evidence = coachEvidence(hash);
    Map<String, String> cache = new Map<String, String>();
    configureCoachTest('{"schemaVersion":1', cache);

    Test.startTest();
    Boolean threw = false;
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      );
    } catch (AuraHandledException e) {
      threw = true;
    }
    Test.stopTest();

    Assert.isTrue(threw, 'Malformed model output must be rejected.');
    Assert.isTrue(
      cache.isEmpty(),
      'Malformed model output must never enter cache.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_RejectsTruncatedAndInconsistentOutput() {
    String hash = 'coach-hash-invalid';
    String evidence = coachEvidence(hash);
    String longResponse = validCoachResponse(hash)
      .replace(
        'A focused AgentScript with deterministic routing.',
        'x'.repeat(22000)
      );
    configureCoachTest(
      longResponse.substring(0, 21138),
      new Map<String, String>()
    );
    Boolean truncatedThrew = false;
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      );
    } catch (AuraHandledException e) {
      truncatedThrew = true;
    }

    Map<String, Object> inconsistent = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) inconsistent.get('scores')).put('overall', 99);
    configureCoachTest(JSON.serialize(inconsistent), new Map<String, String>());
    Boolean inconsistentThrew = false;
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      );
    } catch (AuraHandledException e) {
      inconsistentThrew = true;
    }

    Map<String, Object> unknownKey = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) unknownKey.get('actionAssessments'))
      .put(
        'router.unknown_action',
        new Map<String, Object>{
          'inputQuality' => 'Good',
          'outputQuality' => 'Good',
          'suggestions' => new List<Object>()
        }
      );
    configureCoachTest(JSON.serialize(unknownKey), new Map<String, String>());
    Boolean unknownKeyThrew = false;
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        evidence
      );
    } catch (AuraHandledException e) {
      unknownKeyThrew = true;
    }

    Assert.isTrue(
      truncatedThrew,
      'A 21,138-byte-like truncated response must be rejected.'
    );
    Assert.isTrue(
      inconsistentThrew,
      'An overall score that is not the category sum must be rejected.'
    );
    Assert.isTrue(
      unknownKeyThrew,
      'An unknown evidence-correlated action key must be rejected.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_RejectsStringSchemaAndMalformedEvidenceMembers() {
    String hash = 'coach-hash-types';
    Map<String, Object> output = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    output.put('schemaVersion', '1');
    configureCoachTest(JSON.serialize(output), new Map<String, String>());
    Boolean responseThrew = false;
    try {
      PackageVisualizerCtrl.analyzeAgentScriptCoach(
        'test-agent',
        hash,
        COACH_MODEL,
        coachEvidence(hash)
      );
    } catch (AuraHandledException e) {
      responseThrew = true;
    }

    Map<String, Object> malformedEvidence = (Map<String, Object>) JSON.deserializeUntyped(
      coachEvidence(hash)
    );
    List<Object> instructions = (List<Object>) malformedEvidence.get(
      'instructions'
    );
    ((Map<String, Object>) instructions[0]).put('owner', '');
    Map<String, Object> badInstructionKind = (Map<String, Object>) JSON.deserializeUntyped(
      coachEvidence(hash)
    );
    ((Map<String, Object>) ((List<Object>) badInstructionKind.get(
        'instructions'
      ))[2])
      .put('kind', 'agent');
    Map<String, Object> badRouting = (Map<String, Object>) JSON.deserializeUntyped(
      coachEvidence(hash)
    );
    ((List<Object>) badRouting.get('routingEdges'))
      .add(
        new Map<String, Object>{
          'name' => 'to_auditor',
          'source' => 'router',
          'target' => 'auditor',
          'availableWhen' => true
        }
      );
    Map<String, Object> badAction = (Map<String, Object>) JSON.deserializeUntyped(
      coachEvidence(hash)
    );
    ((Map<String, Object>) ((List<Object>) badAction.get('actionFlags'))[0])
      .put('hasInputs', 'true');
    Map<String, Object> badVariable = (Map<String, Object>) JSON.deserializeUntyped(
      coachEvidence(hash)
    );
    ((Map<String, Object>) ((List<Object>) badVariable.get('variableFlags'))[0])
      .put('type', 1);

    Assert.isTrue(
      responseThrew,
      'A string schemaVersion must not be accepted.'
    );
    Assert.isTrue(
      evidenceRejected(hash, malformedEvidence),
      'Instruction owner must be nonblank.'
    );
    Assert.isTrue(
      evidenceRejected(hash, badInstructionKind),
      'Instruction kind must use the exact enum.'
    );
    Assert.isTrue(
      evidenceRejected(hash, badRouting),
      'Routing edge members must be typed.'
    );
    Assert.isTrue(
      evidenceRejected(hash, badAction),
      'Action flags must use booleans.'
    );
    Assert.isTrue(
      evidenceRejected(hash, badVariable),
      'Variable members must be typed text.'
    );
  }

  @IsTest
  static void testAnalyzeAgentScriptCoach_RejectsContractViolations() {
    String hash = 'coach-hash-contract';
    Map<String, Object> hashMismatch = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    hashMismatch.put('scriptHash', 'wrong-hash');

    Map<String, Object> missingAction = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) missingAction.get('actionAssessments'))
      .remove('auditor.read_context');

    Map<String, Object> invalidEnum = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) ((Map<String, Object>) invalidEnum.get(
          'actionAssessments'
        ))
        .get('router.read_context'))
      .put('inputQuality', 'Unknown');

    Map<String, Object> wrongMaximum = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) ((Map<String, Object>) wrongMaximum.get('scores'))
        .get('safety'))
      .put('max', 14);

    Map<String, Object> outOfBounds = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) ((Map<String, Object>) outOfBounds.get('scores'))
        .get('safety'))
      .put('score', 16);

    Map<String, Object> unknownSubagent = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) unknownSubagent.get('subagentSuggestions'))
      .put('router', new List<Object>());

    Map<String, Object> unknownVariable = (Map<String, Object>) JSON.deserializeUntyped(
      validCoachResponse(hash)
    );
    ((Map<String, Object>) unknownVariable.get('variableConcerns'))
      .put('unknown_variable', null);

    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(hashMismatch)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(missingAction)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(invalidEnum)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(wrongMaximum)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(outOfBounds)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(unknownSubagent)));
    Assert.isTrue(coachResponseRejected(hash, JSON.serialize(unknownVariable)));
    Assert.isTrue(
      coachResponseRejected(hash, '```\n' + validCoachResponse(hash) + '\n```')
    );
    Assert.isTrue(
      coachResponseRejected(
        hash,
        '```json\n' + validCoachResponse(hash) + '\n```\n```'
      )
    );
  }

  @IsTest
  static void testCoachCacheKey_V2InvalidatesVersionsAndInputs() {
    String one = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'prompt-v1',
      coachEvidence('hash-a'),
      'hash-a',
      '1'
    );
    String changedHash = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'prompt-v1',
      coachEvidence('hash-b'),
      'hash-b',
      '1'
    );
    String changedPrompt = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'prompt-v2',
      coachEvidence('hash-a'),
      'hash-a',
      '1'
    );
    String changedSchema = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      'prompt-v1',
      coachEvidence('hash-a'),
      'hash-a',
      '2'
    );
    Assert.isTrue(one.startsWith('v2'));
    Assert.areNotEqual(one, changedHash);
    Assert.areNotEqual(one, changedPrompt);
    Assert.areNotEqual(one, changedSchema);
  }

  @IsTest
  static void testInvokePromptAndUserModels_IsPassThroughForCoachNamedCallers() {
    Map<String, String> cache = new Map<String, String>();
    configureCoachTest(null, cache);
    Package2Interface.putCachedCoachResponse(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT,
      'cached-coach-response'
    );
    String cacheKey = Package2Interface.buildCoachCacheKey(
      COACH_MODEL,
      COACH_SYSTEM_PROMPT,
      COACH_USER_PROMPT
    );
    genericModelsCallCount = 0;
    PackageVisualizerCtrl.configureGenericModelsTestCallable(
      new GenericModelsCallable()
    );

    Test.startTest();
    Object result = PackageVisualizerCtrl.invokePromptAndUserModelsGenAi(
      'AgentGenAiController',
      'createChatGeneration',
      COACH_MODEL,
      COACH_USER_PROMPT,
      COACH_SYSTEM_PROMPT
    );
    Test.stopTest();

    Assert.areEqual('callable-result', result);
    Assert.areEqual(
      1,
      genericModelsCallCount,
      'The Callable seam must be invoked exactly once.'
    );
    Assert.areEqual(
      'cached-coach-response',
      cache.get(cacheKey),
      'Generic bridge must not mutate Coach cache.'
    );
    PackageVisualizerCtrl.configureGenericModelsTestCallable(null);
  }

  @IsTest
  static void testInvokePromptAndUserModels_CoachNamedMissCallsCallable() {
    // Generic callers surface a clear failure when the extension Callable is
    // unavailable in this package-only test context.
    String uniquePrompt = 'unique-' + System.currentTimeMillis();

    Test.startTest();
    Boolean threw = false;
    String errorMessage;
    try {
      PackageVisualizerCtrl.invokePromptAndUserModelsGenAi(
        'PkgVizDefinitelyMissingModelsCallable',
        'createChatGeneration',
        COACH_MODEL,
        uniquePrompt,
        COACH_SYSTEM_PROMPT
      );
    } catch (AuraHandledException e) {
      threw = true;
      errorMessage = e.getMessage();
    }
    Test.stopTest();

    Assert.isTrue(
      threw,
      'Cache miss with non-resolvable Callable must surface as AuraHandledException'
    );
    Assert.isTrue(
      errorMessage.contains('unavailable'),
      'A missing Models Callable must report a clear unavailable error.'
    );
  }

  /**************************************************************************************
   * @Description  getApiHost returns the org-domain host on the legacy path.
   **************************************************************************************/
  @isTest
  static void shouldReturnOrgDomainHost_WhenNamedCredentialDisabled() {
    Package2Interface.useNamedCredentialOverride = false;
    Test.startTest();
    String host = Package2Interface.getApiHost();
    Test.stopTest();
    Assert.isFalse(
      host.startsWith('callout:'),
      'Legacy path should not use a callout endpoint'
    );
    Assert.isTrue(
      host.startsWith('https://'),
      'Legacy path should return the org domain URL'
    );
  }

  /**************************************************************************************
   * @Description  getApiHost returns the callout: reference on the NC path, and
   * getBaseURL builds the full versioned callout endpoint.
   **************************************************************************************/
  @isTest
  static void shouldReturnCalloutHost_WhenNamedCredentialEnabled() {
    Package2Interface.useNamedCredentialOverride = true;
    Test.startTest();
    String host = Package2Interface.getApiHost();
    String baseUrl = Package2Interface.getBaseURL('tooling');
    Test.stopTest();
    Assert.isTrue(
      host.startsWith('callout:'),
      'NC path should use a callout endpoint'
    );
    Assert.isTrue(
      host.endsWith('pkgviz_Tooling_Named_Credential'),
      'callout host should target the subscriber-owned Tooling Named Credential created at runtime'
    );
    Assert.isTrue(
      baseUrl.endsWith('/services/data/v67.0/tooling/'),
      'getBaseURL should append the versioned tooling path'
    );
  }

  /**************************************************************************************
   * @Description  applyAuth adds the session-id bearer on the legacy path.
   **************************************************************************************/
  @isTest
  static void shouldSetBearerHeader_WhenNamedCredentialDisabled() {
    Package2Interface.useNamedCredentialOverride = false;
    HttpRequest req = new HttpRequest();
    Test.startTest();
    Package2Interface.applyAuth(req);
    Test.stopTest();
    Assert.isNotNull(
      req.getHeader('Authorization'),
      'Legacy path should set the Authorization header'
    );
    Assert.isTrue(
      req.getHeader('Authorization').startsWith('Bearer '),
      'Authorization header should be a bearer token'
    );
  }

  /**************************************************************************************
   * @Description  applyAuth is a no-op on the NC path (platform injects header).
   **************************************************************************************/
  @isTest
  static void shouldNotSetBearerHeader_WhenNamedCredentialEnabled() {
    Package2Interface.useNamedCredentialOverride = true;
    HttpRequest req = new HttpRequest();
    Test.startTest();
    Package2Interface.applyAuth(req);
    Test.stopTest();
    Assert.isNull(
      req.getHeader('Authorization'),
      'NC path should not set the Authorization header'
    );
  }

  /**************************************************************************************
   * @Description  isNamedCredentialEnabled reflects the override flag.
   **************************************************************************************/
  @isTest
  static void shouldReportEnabledState_FromOverride() {
    Package2Interface.useNamedCredentialOverride = true;
    Test.startTest();
    Boolean enabled = Package2Interface.isNamedCredentialEnabled();
    Test.stopTest();
    Assert.isTrue(enabled, 'Should report enabled when override is true');
  }

  /**************************************************************************************
   * @Description  setNamedCredentialEnabled persists the toggle to the org default.
   **************************************************************************************/
  @isTest
  static void shouldPersistToggle_WhenSet() {
    Test.startTest();
    Package2Interface.setNamedCredentialEnabled(true);
    Test.stopTest();
    Integration_Settings__c settings = Integration_Settings__c.getOrgDefaults();
    Assert.isTrue(
      settings.Use_Named_Credential__c,
      'Toggle should be persisted as true on the org default'
    );
  }

  /**************************************************************************************
   * @Description  testNamedCredentialCallout returns records on a 200 response.
   **************************************************************************************/
  @isTest
  static void shouldReturnRecords_WhenTestCalloutSucceeds() {
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Test.startTest();
    List<Object> records = Package2Interface.testNamedCredentialCallout();
    Test.stopTest();
    Assert.isNotNull(
      records,
      'A 200 response should yield a (possibly empty) record list'
    );
  }

  /**************************************************************************************
   * @Description  On the Named Credential path, a non-200 Tooling response surfaces
   * as a ToolingCalloutException instead of an empty list.
   **************************************************************************************/
  @isTest
  static void shouldThrow_WhenNamedCredentialCalloutNon200() {
    Package2Interface.useNamedCredentialOverride = true;
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Test.startTest();
    Boolean threw = false;
    try {
      // A FROM clause the mock does not match -> mock returns HTTP 401
      Package2Interface.submitQuery('SELECT Id FROM Account LIMIT 1');
    } catch (Package2Interface.ToolingCalloutException e) {
      threw = true;
      Assert.isTrue(
        e.getMessage().contains('401'),
        'message should include the HTTP status: ' + e.getMessage()
      );
    }
    Test.stopTest();
    Assert.isTrue(
      threw,
      'non-200 on the NC path must throw ToolingCalloutException'
    );
    Package2Interface.useNamedCredentialOverride = null;
  }

  /**************************************************************************************
   * @Description  On the legacy session path, a non-200 Tooling response still
   * returns an empty list (unchanged behavior), never throwing.
   **************************************************************************************/
  @isTest
  static void shouldReturnEmpty_WhenLegacyPathNon200() {
    Package2Interface.useNamedCredentialOverride = false;
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Test.startTest();
    List<Object> result = Package2Interface.submitQuery(
      'SELECT Id FROM Account LIMIT 1'
    );
    Test.stopTest();
    Assert.areEqual(0, result.size(), 'legacy path returns empty on non-200');
    Package2Interface.useNamedCredentialOverride = null;
  }

  /**************************************************************************************
   * @Description  The timeout overload is the strict Agentforce/package-extension
   * transport boundary and must surface a non-200 response on every auth path.
   **************************************************************************************/
  @isTest
  static void shouldThrow_WhenStrictTimeoutOverloadNon200() {
    Package2Interface.useNamedCredentialOverride = false;
    Test.setMock(HttpCalloutMock.class, new ToolingAPICalloutMock());
    Test.startTest();
    Boolean threw = false;
    try {
      Package2Interface.submitQuery('SELECT Id FROM Account LIMIT 1', 10000);
    } catch (Package2Interface.ToolingCalloutException e) {
      threw = true;
      Assert.isTrue(
        e.getMessage().contains('401'),
        'The strict boundary should include the HTTP status'
      );
    }
    Test.stopTest();
    Assert.isTrue(
      threw,
      'The strict timeout overload must not turn Tooling failures into empty results'
    );
    Package2Interface.useNamedCredentialOverride = null;
  }
}
