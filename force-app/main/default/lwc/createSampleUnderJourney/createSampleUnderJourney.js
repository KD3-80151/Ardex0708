import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getRecordData from '@salesforce/apex/JourneySampleController.getRecordData';
import saveSampleData from '@salesforce/apex/JourneySampleController.saveSampleData';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo } from "lightning/uiObjectInfoApi";
import SAMPLE_OBJECT from "@salesforce/schema/Sample_Demo__c";
import getAllPickListVal from '@salesforce/apex/convertJourneyController.getAllPickListVal';
import getCaseRecordTypes from '@salesforce/apex/QuestionnaireMasterAndResp.getCaseRecordTypes';
import getLoggedInUserDetails from '@salesforce/apex/OppAddProductController.getLoggedInUserDetails';
import getPicklistValuesOfCase from '@salesforce/apex/QuestionnaireMasterAndResp.getPicklistValuesOfCase';
import getCtsPersons from '@salesforce/apex/JourneySampleController.getCtsPersons';  
import getCaseCount from '@salesforce/apex/JourneySampleController.getCaseCount'; 
export default class CreateSampleUnderJourney extends LightningElement {
    @track isLoading = true;
    @track secondScreen = true;
    @track thirdScreen = false;
    @track priceBookEntries;
    @track pdts;
    @track noAddressFound = false;
    @track _recordId;
    @track recordName = '';
    @track objectType = '';
    @track objectLabel = '';
    @track relationshipField = '';
    @track formData = {};
    @track keyIndex = 0;
    @track SLI_List = [{ id: 0 }];
    @api visitId = '';
    @track addressOptions = [];
    @track divisionCode = '';
    @track hasDivisionCode = true;
    @track sampleAssigneeOptions = [];
    @track sampleToBeDispatchedOptions = [];
    @track invalidReqDate=false;
    @track invalidDisDate=false;
    @track recordTypes;
    @track selectedrecordTypeId=null;
    @track isTestingRecordType= false;
    @track issamplingRecordType=false;
    @track loggedInUserDetails;
    @track selectedShipAddress;
    @track trainingRequestedByValues;
    @track accountId;
    @track department;
    @track proposedDivisionCode;
    @track isLead = false;
    @track hasProductFamily = false;
    @track isOpportuntiy = false;
    @track contactOptions = [];
    selectedContact;
    @track caseType;
    @track contactList =[];
    @track oppSpecificationProposalUploaded = true;
    @track isCts = false;
    @track caseCountError = '';
    

    @track isDemo = false;
    objByField = {
        Sample_Asignee__c: 'Sample_Demo__c',
        Sample_To_Be_Dispatched__c: 'Sample_Demo__c'
    }
    matchingInfo = {
        primaryField: { fieldPath: "Name" },
        additionalFields: [{ fieldPath: "ProductCode" }],
    };
    displayInfo = {
        additionalFields: ["ProductCode"],
    }
    @track productFilter = {
        criteria: [
                    {
                        fieldPath:'IsActive',
                        operator: 'eq',
                        value: true
                    }

                ]
    }

    @track caseObj={
        RecordTypeId:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
        Status:'New',
        Request_raised_by__c:'',
        Region__c:'',
        Site_details__c:'',
        Training_Requested_By__c:'',
        Location_of_the_site__c:'',
        Other_Area_of_Application__c:'',
        Visit_Date_Time__c:'',
        ContactId:'',
        ContactPhone:'',
        Product_Segement__c:'',
        Product_Sub_Segement__c:'',
        Area_of_Application__c:'',
        Size_of_Sample_in_Sqm__c:'',
        Sample_Executed_By__c:'',
        Applicator_Training_Status__c:'',
        Sample_Approval_status__c:'',
        Is_Material_Available_On_Site__c:'',
        Testing_Category__c:''
    };   


    @track sampleObj = {
        Case_RecordTypeId__c:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
        Case_Request_raised_by__c :'',
        Case_Request_raised_by__c:'',
        Case_Region__c:'',
        Case_Site_details__c:'',
        Case_Training_Requested_By__c:'',
        Case_Location_of_the_site__c:'',
        Case_Other_Area_of_Application__c	:'',
        Case_Visit_Date_Time__c:'',
        Case_Contact__c:'',
        Case_Contact_Phone__c:'',
        Case_Product_Segement__c:'',
        Case_Product_Sub_Segement__c:'',
        Case_Area_of_Application__c:'',
        Size_of_Sample_in_Sqm__c:'',
        Case_Sample_Executed_By__c:'',
        Case_Applicator_Training_Status__c:'',
        Case_Sample_Approval_status__c:'',
        Case_Is_Material_Available_On_Site_c__c:'',
        Case_Testing_Category__c:''
    }

    @wire(getCaseRecordTypes)
        wiredCallback({data,error})
        {
            debugger;
            if(data){
                this.recordTypes=data.filter(item=>{
                    return item.DeveloperName=='On_site_Testing' || item.DeveloperName=='On_site_Sampling'
                })
                                     
            }else if(error){
                console.log(error);
            }
        
        }

        get combinedCondition() {
        return !this.isPOTTestingCategory && !this.isESDTestingCategory; 
    }

    @track selectedTestingCategory=null;
    @track isPOTTestingCategory=false;
    @track isESDTestingCategory=false;
    @track isOtherTestingCategory=false;

    handleTestingCategory(event){
        this.selectedTestingCategory=event.detail.value;
        this.caseObj.Testing_Category__c=this.selectedTestingCategory;
        if(this.selectedTestingCategory && this.selectedTestingCategory=='Pull Out Test'){
            this.isPOTTestingCategory=true;
            this.isESDTestingCategory=false;
            this.isOtherTestingCategory=false;
        }else if(this.selectedTestingCategory && this.selectedTestingCategory=='ESD'){
            this.isPOTTestingCategory=false;
            this.isESDTestingCategory=true;
            this.isOtherTestingCategory=false;
        }
        else if(this.selectedTestingCategory && this.selectedTestingCategory=='Other'){
            this.isPOTTestingCategory=false;
            this.isESDTestingCategory=false;
            this.isOtherTestingCategory=true;
        }
    }

         @track productSegmentValues;
    @track productSubSegmentValues;
    @track areaOfApplicationValues;
    @track sampleExecutedByValues;
    @track applicatorTrainingValues;
    @track sampleApprovalStatusValues;
    @track isMaterialAvailableValues;
    @track testingCategoryValues;
    @track availabilityOfCutTilesValues;
    @track contactValues;
    @track trainingRequestedByValues;
    @track selectedProductSegement;
    @track issamplingRecordType=false;
    @track isTestingRecordType=false;
    @track hasOppProds=true;

        @wire(getPicklistValuesOfCase)
            wiredPicklistValues({data,error}){
                debugger;
                if(data){
                    this.productSegmentValues=data.productSegmentValues.map(item=> ({label:item,value:item}));
                    this.productSubSegmentValues=data.productSubSegmentValues.map(item=> ({label:item,value:item}));
                    this.areaOfApplicationValues=data.areaOfApplicationValues.map(item=> ({label:item,value:item}));
                    this.sampleExecutedByValues=data.sampleExecutedByValues.map(item=> ({label:item,value:item}));
                    this.applicatorTrainingValues=data.applicatorTrainingValues.map(item=> ({label:item,value:item}));
                    this.sampleApprovalStatusValues=data.sampleApprovalStatusValues.map(item=> ({label:item,value:item}));
                    this.isMaterialAvailableValues=data.isMaterialAvailableValues.map(item=> ({label:item,value:item}));
                    this.testingCategoryValues=data.testingCategoryValues.map(item=>({label:item,value:item}))
                    this.availabilityOfCutTilesValues=data.availabilityOfCutTilesValues.map(item=>({label:item,value:item}));
                    this.contactValues=data.contactList.map(item=>({label:item.Name,value:item.Id}));
                    this.trainingRequestedByValues=data.trainingRequestedByValues.map(item=>({label:item.Name,value:item.Id}));
                }else if(error){
                    console.log(error);
                }
            }

        @wire(getLoggedInUserDetails)
            wiredUserDetails({data,error}){
                if(data){
                    this.loggedInUserDetails=data;
                    this.caseObj.Request_raised_by__c=data.Id;
                }else if(error){
                    console.log(error);
                }
        
            }

    connectedCallback(){
        this.getAllPicklistValues();
    }
    getAllPicklistValues() {
        debugger;
        getAllPickListVal({ ObjectByField: this.objByField })
        .then(result => {
            this.processPicklistValues(result);
        })
        .catch(error => {
            console.error('Error==>' + error);
        });
    }
    processPicklistValues(result){
        if (result) {
            this.sampleAssigneeOptions = this.mapToLabelValuePair(result['Sample_Asignee__c']);
            this.sampleToBeDispatchedOptions = this.mapToLabelValuePair(result['Sample_To_Be_Dispatched__c']);
        }
    }
    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }

        // Works for Desktop & Mobile
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;

        if (recordId && recordId !== this._recordId) {
            this._recordId = recordId;
            this.loadRecordData();
        }
    }

    loadRecordData() {
        debugger;
        this.isLoading = true;
        const value = this._recordId;
        getRecordData({ recordId: this._recordId })
        .then(result => {
            debugger;
            this.priceBookEntries = result.priceBookEntries;
            this.pdts = result.pdts;
            this.objectType = result.objectType;
            
            if (this.objectType === 'Lead') {
                this.recordName = result.lead.Name;
                this.objectLabel = 'Lead';
                this.isLead = true;
                this.relationshipField = 'Lead__c';
                this.formData.Lead__c = value;
                 this.department = result?.lead?.Business_Unit__c || null;
                this.proposedDivisionCode = result?.lead?.Proposed_division_code__c || null;
                this.caseType = '(On-site Sampling)';
                this.isTestingRecordType=false;
            this.issamplingRecordType=true;
            } else if (this.objectType === 'Account') {
                this.recordName = result.account.Name;
                this.objectLabel = 'Account';
                this.relationshipField = 'Account__c';
                this.formData.Account__c = value;
                this.accountId = result.account.Id;
                this.department = result?.account?.Business_Unit__c || null;
                this.proposedDivisionCode = result?.account?.Proposed_division_code__c || null;

            } else if (this.objectType === 'Opportunity') {
                this.recordName = result.opportunity.Name;
                this.objectLabel = 'Opportunity';
                this.relationshipField = 'Opportunity__c';
                this.isOpportuntiy = true;
                this.hasProductFamily = result.opportunity.Product_Type__c!=null;
                this.formData.Opportunity__c = value;
                this.accountId = result.opportunity.AccountId;
                this.department = result?.opportunity?.Account?.Business_Unit__c || null;
                this.proposedDivisionCode = result?.opportunity?.Account?.Proposed_division_code__c || null;
                this.oppSpecificationProposalUploaded = result?.opportunity?.RecordType?.DeveloperName === 'Specification' && result?.opportunity?.Proposal_Uploaded__c === true ? true : false;
                this.oppSpecificationProposalUploaded = result?.opportunity?.RecordType?.DeveloperName === 'Sales'?true:this.oppSpecificationProposalUploaded;
                this.hasOppProds = (result?.opportunity?.OpportunityLineItems?.length > 0);

                

                if(this.hasProductFamily && this.isOpportuntiy){
                    this.productFilter = {
                        criteria:[
                                    {
                                        fieldPath:'IsActive',
                                        operator: 'eq',
                                        value: true
                                    },{
                                        fieldPath :'Family',
                                        operator:'eq',
                                        value:result.opportunity.Product_Type__c
                                    }

                                ]}
                }
                if(this.hasProductFamily){
                    this.isOpportuntiy = false;
                    this.hasProductFamily = false;
                }

            }
            this.divisionCode = result.divisionCode;
            this.hasDivisionCode = this.divisionCode != null ? true : false;
            this.processAddresses(result);
            
            this.isLoading = false;
            if(result.contacts != undefined){
                this.contactOptions = result.contacts.map(con => ({
                label: con.Name,
                value: con.Id
            }));

            this.contactList = result.contacts;

            }
            

            
          
            

        })
        .catch(error => {
            console.error(error);
            this.showToast('Error', 'Failed to load record data', 'error');
            this.isLoading = false;
        });
    }

    

    get recordId() {
        return this._recordId;
    }

    processAddresses(result) {
        debugger;
        this.addressOptions = [];
        
        if (this.objectType === 'Lead' && result.lead) {
            const lead = result.lead;
            if (lead.Street || lead.City || lead.State || lead.PostalCode || lead.Country) {
                const addressParts = [lead.Street, lead.City, lead.State, lead.PostalCode, lead.Country].filter(part => part);
                this.addressOptions.push({
                    key: 'lead_address',
                    type: 'Lead Address',
                    formatted: addressParts.join(', '),
                    selected: true,
                    street: lead.Street || '',
                    city: lead.City || '',
                    state: lead.State || '',
                    postalCode: lead.PostalCode || '',
                    country: lead.Country || '',
                    sorceOfAddress:"Lead"
                });
                console.log('addressOptions==>'+this.addressOptions);
                
                this.setAddressFormData(this.addressOptions[0]);
            }
            
            if (
                lead &&
                lead.Project__r &&
                (
                    lead.Project__r.Project_Location__Street__s ||
                    lead.Project__r.Project_Location__StateCode__s ||
                    lead.Project__r.Project_Location__City__s ||
                    lead.Project__r.Project_Location__CountryCode__s ||
                    lead.Project__r.Project_Location__PostalCode__s
                )
            ) {
                const addressParts = [
                    lead.Project__r.Project_Location__Street__s,
                    lead.Project__r.Project_Location__City__s,
                    lead.Project__r.Project_Location__StateCode__s,
                    lead.Project__r.Project_Location__PostalCode__s,
                    lead.Project__r.Project_Location__CountryCode__s
                ].filter(part => part);

                if (addressParts.length > 0) {
                    this.addressOptions.push({
                        key: 'lead_address',
                        type: 'Lead Address',
                        formatted: addressParts.join(', '),
                        selected: false,
                        street: lead.Project__r.Project_Location__Street__s || '',
                        city: lead.Project__r.Project_Location__City__s || '',
                        state: lead.Project__r.Project_Location__StateCode__s || '',
                        postalCode: lead.Project__r.Project_Location__PostalCode__s || '',
                        country: lead.Project__r.Project_Location__CountryCode__s || '',
                        sorceOfAddress: 'Project'
                    });
                }
            }

            console.log('addressOptions ==> ' + JSON.stringify(this.addressOptions));

        } 
        else if (this.objectType === 'Account' && result.account) {
            const account = result.account;
            
            // if (account.BillingStreet || account.BillingCity || account.BillingState || account.BillingPostalCode || account.BillingCountry) {
            //     const billingParts = [account.BillingStreet, account.BillingCity, account.BillingState, account.BillingPostalCode, account.BillingCountry].filter(part => part);
            //     this.addressOptions.push({
            //         key: 'billing_address',
            //         type: 'Billing Address',
            //         formatted: billingParts.join(', '),
            //         selected: this.addressOptions.length === 0,
            //         street: account.BillingStreet || '',
            //         city: account.BillingCity || '',
            //         state: account.BillingState || '',
            //         postalCode: account.BillingPostalCode || '',
            //         country: account.BillingCountry || '',
            //         sorceOfAddress:"Account"
            //     });
            // }
            
            if (account.ShippingStreet || account.ShippingCity || account.ShippingState || account.ShippingPostalCode || account.ShippingCountry) {
                const shippingParts = [account.ShippingStreet, account.ShippingCity, account.ShippingState, account.ShippingPostalCode, account.ShippingCountry].filter(part => part);
                this.addressOptions.push({
                    key: 'shipping_address',
                    type: 'Shipping Address',
                    formatted: shippingParts.join(', '),
                    selected: this.addressOptions.length === 0,
                    street: account.ShippingStreet || '',
                    city: account.ShippingCity || '',
                    state: account.ShippingState || '',
                    postalCode: account.ShippingPostalCode || '',
                    country: account.ShippingCountry || '',
                    sorceOfAddress:"Account"
                });
            }

            const project = account?.Project__r;

            const street = project?.Project_Location__Street__s ?? '';
            const city = project?.Project_Location__City__s ?? '';
            const state = project?.Project_Location__StateCode__s ?? '';
            const postalCode = project?.Project_Location__PostalCode__s ?? '';
            const country = project?.Project_Location__CountryCode__s ?? '';

            const shippingParts = [street, city, state, postalCode, country].filter(part => part);

            // ✅ Push only if at least one address part exists
            if (shippingParts.length > 0) {
                this.addressOptions.push({
                    key: 'project_address',
                    type: 'Project Address',
                    formatted: shippingParts.join(', '),
                    selected: this.addressOptions.length === 0,
                    street: street,
                    city: city,
                    state: state,
                    postalCode: postalCode,
                    country: country,
                    sorceOfAddress: "Project"
                });
            }

            
            if (result.addresses && result.addresses.length > 0) {
                result.addresses.forEach((addr, index) => {
                    const addressParts = [addr.Shipping_Address__Street__s, addr.Shipping_Address__City__s, 
                                         addr.Shipping_Address__StateCode__s, addr.Shipping_Address__PostalCode__s, 
                                         addr.Shipping_Address__CountryCode__s].filter(part => part);
                      if (addressParts.length > 0) {                    
                    this.addressOptions.push({
                        key: `custom_address_${index}`,
                        type: addr.Name || 'Custom Address',
                        formatted: addressParts.join(', '),
                        selected: this.addressOptions.length === 0,
                        street: addr.Shipping_Address__Street__s || '',
                        city: addr.Shipping_Address__City__s || '',
                        state: addr.Shipping_Address__StateCode__s || '',
                        postalCode: addr.Shipping_Address__PostalCode__s || '',
                        country: addr.Shipping_Address__CountryCode__s || '',
                        sorceOfAddress:"Account"
                    });
                }
                });
            }

            if (result.associateAccountAddress && result.associateAccountAddress.length > 0) {
                result.associateAccountAddress.forEach((addr, index) => {
                    console.log('addr==>'+addr);
                   const associatedAccount = addr?.Associated_Account__r;

const associateAddressParts = [
    associatedAccount?.ShippingStreet,
    associatedAccount?.ShippingCity,
    associatedAccount?.ShippingState,
    associatedAccount?.ShippingPostalCode,
    associatedAccount?.ShippingCountry
].filter(part => part);

  if (associateAddressParts.length > 0) {      
this.addressOptions.push({
    key: `Associate_address_${index}`,
    type: addr?.Name ?? 'Associate Address',
    formatted: associateAddressParts.join(', ') || 'No Address Available',
    selected: this.addressOptions.length === 0,
    street: associatedAccount?.ShippingStreet ?? '',
    city: associatedAccount?.ShippingCity ?? '',
    state: associatedAccount?.ShippingState ?? '',
    postalCode: associatedAccount?.ShippingPostalCode ?? '',
    country: associatedAccount?.ShippingCountry ?? '',
    sorceOfAddress: "Associate Account"
});
  }

                });
            }
            
            if (this.addressOptions.length > 0) {
                this.setAddressFormData(this.addressOptions[0]);
            }
        }
        else if (this.objectType === 'Opportunity' && result.opportunity) {
            const opportunity = result.opportunity;
            
            if (opportunity.Billing_Address__Street__s || opportunity.Billing_Address__City__s || 
                opportunity.Billing_Address__StateCode__s || opportunity.Billing_Address__PostalCode__s || 
                opportunity.Billing_Address__CountryCode__s) {
                const billingParts = [opportunity.Billing_Address__Street__s, opportunity.Billing_Address__City__s, 
                                     opportunity.Billing_Address__StateCode__s, opportunity.Billing_Address__PostalCode__s, 
                                     opportunity.Billing_Address__CountryCode__s].filter(part => part);
                this.addressOptions.push({
                    key: 'billing_address',
                    type: 'Billing Address',
                    formatted: billingParts.join(', '),
                    selected: this.addressOptions.length === 0,
                    street: opportunity.Billing_Address__Street__s || '',
                    city: opportunity.Billing_Address__City__s || '',
                    state: opportunity.Billing_Address__StateCode__s || '',
                    postalCode: opportunity.Billing_Address__PostalCode__s || '',
                    country: opportunity.Billing_Address__CountryCode__s || '',
                    sorceOfAddress:"Opportunity"
                });
            }
            
            if (opportunity.Shipping_Address__Street__s || opportunity.Shipping_Address__City__s || 
                opportunity.Shipping_Address__StateCode__s || opportunity.Shipping_Address__PostalCode__s || 
                opportunity.Shipping_Address__CountryCode__s) {
                const shippingParts = [opportunity.Shipping_Address__Street__s, opportunity.Shipping_Address__City__s, 
                                      opportunity.Shipping_Address__StateCode__s, opportunity.Shipping_Address__PostalCode__s, 
                                      opportunity.Shipping_Address__CountryCode__s].filter(part => part);
                this.addressOptions.push({
                    key: 'shipping_address',
                    type: 'Shipping Address',
                    formatted: shippingParts.join(', '),
                    selected: this.addressOptions.length === 0,
                    street: opportunity.Shipping_Address__Street__s || '',
                    city: opportunity.Shipping_Address__City__s || '',
                    state: opportunity.Shipping_Address__StateCode__s || '',
                    postalCode: opportunity.Shipping_Address__PostalCode__s || '',
                    country: opportunity.Shipping_Address__CountryCode__s || '',
                    sorceOfAddress:"Opportunity"
                });
            }

             const project = opportunity?.Project__r;
             console.log('project==>'+project);

            const street = project?.Project_Location__Street__s ?? '';
            const city = project?.Project_Location__City__s ?? '';
            const state = project?.Project_Location__StateCode__s ?? '';
            const postalCode = project?.Project_Location__PostalCode__s ?? '';
            const country = project?.Project_Location__CountryCode__s ?? '';

            const shippingParts = [street, city, state, postalCode, country].filter(part => part);

            // ✅ Push only if at least one address part exists
            if (shippingParts.length > 0) {
                this.addressOptions.push({
                    key: 'project_address',
                    type: 'Project Address',
                    formatted: shippingParts.join(', '),
                    selected: this.addressOptions.length === 0,
                    street: street,
                    city: city,
                    state: state,
                    postalCode: postalCode,
                    country: country,
                    sorceOfAddress: "Project"
                });
            }


            if (result.associateAccountAddress && result.associateAccountAddress.length > 0) {
                result.associateAccountAddress.forEach((addr, index) => {
                    console.log('addr==>'+addr);
                   const associatedAccount = addr?.Account__r;

                    const associateAddressParts = [
                        associatedAccount?.ShippingStreet,
                        associatedAccount?.ShippingCity,
                        associatedAccount?.ShippingState,
                        associatedAccount?.ShippingPostalCode,
                        associatedAccount?.ShippingCountry
                    ].filter(part => part);

                    if (associateAddressParts.length > 0) {      
                    this.addressOptions.push({
                        key: `Associate_address_${index}`,
                        type: addr?.Name ?? 'Associate Address',
                        formatted: associateAddressParts.join(', ') || 'No Address Available',
                        selected: this.addressOptions.length === 0,
                        street: associatedAccount?.ShippingStreet ?? '',
                        city: associatedAccount?.ShippingCity ?? '',
                        state: associatedAccount?.ShippingState ?? '',
                        postalCode: associatedAccount?.ShippingPostalCode ?? '',
                        country: associatedAccount?.ShippingCountry ?? '',
                        sorceOfAddress: "Associate Account"
                    });
                    }

                                    });
                                }
            
            if (this.addressOptions.length > 0) {
                this.setAddressFormData(this.addressOptions[0]);
            }
        }

        if (this.addressOptions && this.addressOptions.length > 0) {
            const uniqueMap = new Map();
            this.addressOptions.forEach(addr => {
                uniqueMap.set(addr.formatted, addr);
            });
            this.addressOptions = Array.from(uniqueMap.values());
        }

        console.log('Unique addressOptions ==> ' + JSON.stringify(this.addressOptions));
        
        this.noAddressFound = this.addressOptions.length === 0;
    }

    @track filteredSubSegementValues;
    handleProductSegmentChange(event){
        debugger;
        this.selectedProductSegement=event.detail.value;
        this.caseObj.Product_Segement__c=this.selectedProductSegement;
        if(this.productSubSegmentValues && this.selectedProductSegement){
        if(this.selectedProductSegement=='Tiling solutions'){
            this.filteredSubSegementValues=this.productSubSegmentValues.filter(item=>{
                return item.value=='Tile adhesives' || item.value=='Tile Grouts' || item.value=='Tile care ( sealers/Cleaners)'
            })
        }
        else if(this.selectedProductSegement=='Waterproofing'){
            this.filteredSubSegementValues=this.productSubSegmentValues.filter(item=>{
                return item.value=='Waterproofing'
            })
        }
        else if(this.selectedProductSegement=='Flooring Solutions'){
            this.filteredSubSegementValues=this.productSubSegmentValues.filter(item=>{
                return item.value=='Flooring Solutions'
            })
        }
        else if(this.selectedProductSegement=='Flooring Adhesives for Vinly,carpet etc'){
            this.filteredSubSegementValues=this.productSubSegmentValues.filter(item=>{
                return item.value=='Flooring Adhesives for Vinly,carpet etc'
            })
        }
        else if(this.selectedProductSegement=='Concrete Repair & Protection'){
            this.filteredSubSegementValues=this.productSubSegmentValues.filter(item=>{
                return item.value=='Concrete Repair & Protection'
            })
        }

       }
    }
    @track selectedProductSubSegement;
    @track filteredAreaOfApplications;
    handleProductSubSegmentChange(event){
        debugger;
       this.selectedProductSubSegement=event.detail.value;
       this.caseObj.Product_Sub_Segement__c=this.selectedProductSubSegement;
       if(this.selectedProductSubSegement && this.areaOfApplicationValues){
          if(this.selectedProductSubSegement=='Tile adhesives'){
            this.filteredAreaOfApplications=this.areaOfApplicationValues.filter(item=>{
                return item.value=='Other' || item.value=='Polymer modified mortar/Screed' || item.value=='Cementitious - Plaster/ screed' || item.value=='Metal' || item.value=='Fibre cement board' || item.value=='Wooden/MDF Board' || item.value=='Gypsum Board' || item.value=='Concrete shear Wall (Mivon) Aluminium shutter' || item.value=='Concrete Wall Regular' || item.value=='Concrete Floor' || item.value=='Flexible Substrates - Dry Wall' || item.value=='Concrete + Curing Compound' || item.value=='Blockwork' || item.value=='Waterproofing Coating - PU'|| item.value=='Waterproofing Coating - Cementitious/Acrylic' || item.value=='Tile on Tile'
            })
           }
           else if (this.selectedProductSubSegement == 'Tile Grouts') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Other' 
                        || item.value == 'Artificial/Engineered Stone'
                        || item.value == 'Sand Stone'
                        || item.value == 'Marble'
                        || item.value == 'Granite Stone'
                        || item.value == 'Paver Tile/Stone'
                        || item.value == 'Clay Tile'
                        || item.value == 'Industrial/Acid Resistance Tile'
                        || item.value == 'Italian Marble'
                        || item.value == 'Glass Mosaic Tile'
                        || item.value == 'Vitrified Tile'
                        || item.value == 'Ceramic Tiles';
                });
            }
            else if (this.selectedProductSubSegement == 'Tile care (sealers/Cleaners)') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Other'
                        || item.value == 'Artificial/Engineered Stone'
                        || item.value == 'Sand Stone'
                        || item.value == 'Marble'
                        || item.value == 'Granite Stone'
                        || item.value == 'Paver Tile/Stone'
                        || item.value == 'Clay Tile'
                        || item.value == 'Industrial/Acid Resistance Tile'
                        || item.value == 'Italian Marble'
                        || item.value == 'Glass Mosaic Tile'
                        || item.value == 'Vitrified Tile'
                        || item.value == 'Ceramic Tiles';
                });
            }
            else if (this.selectedProductSubSegement == 'Waterproofing') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Flexible Substrates - Dry Wall'
                        || item.value == 'Concrete Floor'
                        || item.value == 'Concrete Wall Regular'
                        || item.value == 'Concrete shear Wall (Mivon) Aluminium shutter'
                        || item.value == 'Under Raft'
                        || item.value == 'Retaining wall'
                        || item.value == 'Old Mosaic/Marble/Floor tiles'
                        || item.value == 'Isolated Footings'
                        || item.value == 'Gypsum Board'
                        || item.value == 'Wooden/MDF Board'
                        || item.value == 'Fibre cement board'
                        || item.value == 'Metal'
                        || item.value == 'Cementitious - Plaster/ screed'
                        || item.value == 'Polymer modified mortar/Screed'
                        || item.value == 'Other';
                });
            }
            else if (this.selectedProductSubSegement == 'Flooring Solutions') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Metal'
                        || item.value == 'Cementitious - Plaster/ screed'
                        || item.value == 'Concrete Floor - VDF'
                        || item.value == 'Polymer modified mortar/Screed'
                        || item.value == 'Cementitious Wall- Plaster/Render'
                        || item.value == 'Concrete Floor Manual Finish'
                        || item.value == 'Other';
                });
            }
            else if (this.selectedProductSubSegement == 'Flooring Adhesives for Vinly,carpet etc') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Metal'
                        || item.value == 'Cementitious - Plaster/ screed'
                        || item.value == 'Concrete Floor - VDF'
                        || item.value == 'Polymer modified mortar/Screed'
                        || item.value == 'Concrete Floor Manual Finish'
                        || item.value == 'Other';
                });
            }
            else if (this.selectedProductSubSegement == 'Concrete Repair & Protection') {
                this.filteredAreaOfApplications = this.areaOfApplicationValues.filter(item => {
                    return item.value == 'Cementitious Grout'
                        || item.value == 'Epoxy Grout'
                        || item.value == 'Structural Repair'
                        || item.value == 'Chemical Anchor'
                        || item.value == 'Epoxy Injection'
                        || item.value == 'Concrete Protection'
                        || item.value == 'Other';
                });
            }
        }
    }

    handleInputsChange(event){
        debugger;
        const field=event.target.name;
        const value=event.target.value;
        if(field=='Visit_Date_Time__c' && value && this.formData.Sample_Required_Date__c){
            const visitdate = new Date(value);
            const sampledate = new Date(this.formData.Sample_Required_Date__c);
            visitdate.setHours(0,0,0,0);
            sampledate.setHours(0,0,0,0);
            if(visitdate < sampledate){
                this.showToast('Error','Visit date time should be greater than or equal to sample required date','error');
                return;
            }
        }
        this.caseObj[field]=value;
        if(field == 'ContactId'){
             this.caseObj['ContactPhone']= this.contactList.find(contact => contact.Id === value)?.Phone;
            
        }
    }


    @track showOtherAreaOfApplication = false

    handleDropDownChange(event){
        debugger;
        const field=event.target.name;
        const value=event.detail.value;
        this.caseObj[field]=value;
        if(field == 'Area_of_Application__c' && value == 'Other'){
            this.showOtherAreaOfApplication = true;
        }
        else{
            this.showOtherAreaOfApplication = false;
        }
    }

    setAddressFormData(address) {
        debugger;
        this.caseCountError = '';
        this.formData['Ship_To__Street__s'] = address.street || '';
        this.formData['Ship_To__City__s'] = address.city || '';
        this.formData['Ship_To__StateCode__s'] = address.state || '';
        this.formData['Ship_To__PostalCode__s'] = address.postalCode || '';
        this.formData['Ship_To__CountryCode__s'] = address.country || '';

        this.selectedShipAddress = address;
                this.caseObj.Region__c = this.selectedShipAddress ? this.selectedShipAddress.state 
                        ? this.selectedShipAddress.state 
                        : '' : '';
                console.log('Selected Shipping Address:', this.selectedShipAddress);

        let addr;

        // Check whether selectedShipAddress is a string or object
        if (typeof this.selectedShipAddress === 'string') {
            // Parse only if it's a string
            addr = JSON.parse(this.selectedShipAddress);
        } else {
            // Already an object
            addr = this.selectedShipAddress;
        }

        console.log('addr--->', addr);
        console.log('Parsed Address Object:', addr);

        // Build formatted address safely
        this.caseObj.Location_of_the_site__c = `${addr.street || ''}, ${addr.state || ''}, ${addr.postalCode || ''}, ${addr.country || ''}`;
        this.formData['Case_no__c'] = null;
        this.formData['Case_Owner_name__c'] = null;
        this.getCtsPersons(addr.postalCode);

                
    }

    @track casePersonOptions = [];

    getCtsPersons(postalCode){
        debugger;
         getCtsPersons({ postalCode: postalCode })
            .then(result => {
                debugger;
                 this.casePersonOptions = result.map(rec => ({
                    label: rec.Assigned_To__r.Name,
                    value: rec.Assigned_To__c
                }));
                this.error = undefined;
            })
            .catch(error => {
                this.error = error;
                this.casePersonOptions = [];
                
            });
    }
    

    handleAddressSelect(event) {
        const selectedKey = event.target.value;
        this.addressOptions = this.addressOptions.map(addr => {
            addr.selected = addr.key === selectedKey;
            if (addr.selected) {
                this.setAddressFormData(addr);
            }
            return addr;
        });

       
                
            
    }

    handleSelect(event) {
            const selectedId = event.target.dataset.id;
            this.shipAddresses = this.shipAddresses.map(addr => ({
                ...addr,
                selected: addr.Id === selectedId
            }));
            const selected = this.compoundShipAddr.find(addr => addr.Id === selectedId);
            if (selected) {
                this.selectedShipAddress = selected.address;
                this.caseObj.Region__c = this.selectedShipAddress ? this.selectedShipAddress.state 
                        ? this.selectedShipAddress.state 
                        : '' : '';
                console.log('Selected Shipping Address:', JSON.stringify(this.selectedShipAddress));
                console.log('Selected Shipping Address:', this.selectedShipAddress);

                let addr;

                    
                if (typeof this.selectedShipAddress === 'string') {
                  
                    addr = JSON.parse(this.selectedShipAddress);
                } else {
                   
                    addr = this.selectedShipAddress;
                }

                console.log('addr--->', addr);

                // Build formatted address safely
                this.caseObj.Location_of_the_site__c = `${addr.street || ''}, ${addr.state || ''}, ${addr.postalCode || ''}, ${addr.country || ''}`;


                            }
                        }

    handleSampleDemoChange(event) {
        debugger;
        
        const field = event.target.dataset.field;
        const value = event.target.value;
        
        this.formData[field] = value;
        if(field == 'Case_no__c'){
             this.caseCountError = '';
            const selectedValue = this.formData['Case_no__c'];
             const selectedOption = this.casePersonOptions.find(opt => opt.value === selectedValue);
            this.formData['Case_Owner_name__c'] = selectedOption.label;
        }
        if(field == 'Sample_Asignee__c' && value == 'CTS'){
            this.isCts = true;
        }else if(field == 'Sample_Asignee__c'){
            this.isCts = false;
            this.formData['Case_Owner_name__c'] = '';
             this.formData['Case_no__c'] = null;
        }
        if(this.formData.Sample_Asignee__c == 'CTS' && this.formData['Case_no__c'] && this.formData['Sample_Required_Date__c']){
            this.getCaseCount(this.formData['Case_no__c'],this.formData['Sample_Required_Date__c']);
             
        }
    }

    handleInputChange(event) {
        debugger;
        const ident = event.target.dataset.key;
        const index = event.target.dataset.index;
        if (ident === 'SLI') {
            const field = event.target.fieldName ? event.target.fieldName : event.target.name;
            if (this.priceBookEntries == undefined || this.priceBookEntries.length == 0) {
                this.showToast('Warning', 'Please ensure Proposed Division Code is set on lead and pricebook is available for that division.', 'warning');
                return;
            }
            if (field == 'Product__c') {
                const pdtId = event.detail.recordId;
                this.SLI_List[index].Product__c = pdtId;
                // this.SLI_List[index].Quantity_Unit_Of_Measure__c = (pdtId != undefined && pdtId != '') ?
                //     this.pdts.find(pdt => pdt.Id == pdtId).QuantityUnitOfMeasure : '-';
                this.SLI_List[index].ProductCode = (pdtId != undefined && pdtId != '') ? this.priceBookEntries.find(pbe => pbe.Product2Id == pdtId).Product2.ProductCode : '';
                this.SLI_List[index].List_Price__c = (pdtId != undefined && pdtId != '') ? this.priceBookEntries.find(pbe => pbe.Product2Id == pdtId).UnitPrice : 0;
                this.SLI_List[index].Total_Price__c = this.SLI_List[index].Quantity__c ? (this.SLI_List[index].Quantity__c * this.SLI_List[index].List_Price__c) : 0;
                this.SLI_List[index].UOM__c =   this.SLI_List[index].UOM__c = this.pdts.find(prod => prod.Id === pdtId)?.QuantityUnitOfMeasure ?? 'None';

                
            }
            if (field == 'Quantity__c') {
                const quantity = event.detail.value;
                this.SLI_List[index].Total_Price__c = quantity ? (quantity * (this.SLI_List[index].List_Price__c ? this.SLI_List[index].List_Price__c : 0)) : 0;
            }
            if(field != 'Product__c'){
                this.SLI_List[index][field] = String(event.detail.value);
            }
        }
    }

    @track isPOTTestingCategory=false;
    @track isESDTestingCategory= false;
    @track isOtherTestingCategory= false;


    handleRecordTypeChange(event){
        debugger;
        this.isPOTTestingCategory=false;
        this.isESDTestingCategory=false;
        this.isOtherTestingCategory=false;
        const val=event.target.value;
        if(val!=null){
            this.selectedrecordTypeId=val;
            this.caseObj.RecordTypeId=this.selectedrecordTypeId;
        }
        this.recordTypes=this.recordTypes.map(item=>{
        if(item.Id==val && item.DeveloperName=='On_site_Sampling'){
            this.isTestingRecordType=false;
            this.issamplingRecordType=true;
            this.caseType = '(On-site Sampling)';
            
        }
        if(item.Id==val && item.DeveloperName=='On_site_Testing'){
            this.issamplingRecordType=false;
            this.isTestingRecordType=true;
            this.caseType = '(On-site Testing)';
            
        }
        if(item.Id==val){
            return {...item,selected:true}
        }else{
            return {...item,selected:false}
        }
        })
        this.caseObj={
                    RecordTypeId:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
                    Status:'New',
                    Request_raised_by__c:this.loggedInUserDetails.Id,
                    Region__c: this.selectedShipAddress ? this.selectedShipAddress.state 
                            ? this.selectedShipAddress.state 
                            : '' : '',
                    Site_details__c:'',
                    Location_of_the_site__c:'',
                    Training_Requested_By__c:'',
                    Visit_Date_Time__c:'',
                     ContactId:'',
                    ContactPhone:'',
                    Product_Segement__c:'',
                    Product_Sub_Segement__c:'',
                    Area_of_Application__c:'',
                    Other_Area_of_Application__c:'',
                    Size_of_Sample_in_Sqm__c:'',
                    Sample_Executed_By__c:'',
                    Applicator_Training_Status__c:'',
                    Sample_Approval_status__c:'',
                    Is_Material_Available_On_Site__c:'',
                    Testing_Category__c:''
                };

                  let addr;


        if (typeof this.selectedShipAddress === 'string') {
            addr = JSON.parse(this.selectedShipAddress);
        } else {

            addr = this.selectedShipAddress;
        }
        console.log('addr--->', addr);
        console.log('Parsed Address Object:', addr);
        this.caseObj.Location_of_the_site__c = `${addr.street || ''}, ${addr.state || ''}, ${addr.postalCode || ''}, ${addr.country || ''}`;

                
    }



    handleNext() {
        debugger;
        if(!this.formData.Name || !this.formData.Sample_Asignee__c  || !this.formData.Sample_To_Be_Dispatched__c || !this.formData.Sample_Required_Date__c) {
            this.showToast('Error', 'Please fill all the required fields!!!!', 'error');
            return;
        }
        if(this.formData.Sample_Asignee__c == 'CTS' && !this.formData['Case_no__c']){
            this.showToast('Error', 'Please fill the Case owner', 'error');
             return;
        }
        

        if(this.middleSecThirScreen){
            if(this.caseObj.Visit_Date_Time__c=='' || this.caseObj.Visit_Date_Time__c==null){
                this.showToast('Error', 'Please Select Valid Visit Date Time.', 'error');
                return;
            }

            this.middleSecThirScreen = false;
            this.thirdScreen = true;
            this.issamplingRecordType = false;
            this.isTestingRecordType = false;
            if(this.caseType != '' || this.caseType != null){
                this.caseObj.RecordTypeId = this.recordTypes.find(rt => rt.DeveloperName === 'On_site_Sampling').Id;
            }
            return;
            
        }
        // if(this.invalidReqDate){
        //     this.showToast('Error', 'Sample Required Date should be in future.', 'error');
        //     return;
        // }
        // if(this.invalidDispatchDate){
        //     this.showToast('Error', 'Sample Dispatch Date should be in future.', 'error');
        //     return;
        // }
        if(this.formData.Sample_Asignee__c == 'CTS'){
            this.secondScreen = false;
            this.middleSecThirScreen = true;

        }else{
              this.secondScreen = false;
                this.thirdScreen = true;

        }
      
    }

    getCaseCount(caseOwnerId,samplereqDate){
        debugger;
        getCaseCount({ caseOwnerId: caseOwnerId,samplereqDate:samplereqDate })
        .then(result => {
            debugger;
            console.log('Case count for today:', result);
            this.caseCount = result; 
              if (result >= 2) {
                this.caseCountError = 'Already two cases are assigned to this user with the  Sample required date. Selecting the same user will forward the case to the manager.';
              }else{
                this.caseCountError = '';
              }
        })
        .catch(error => {
            console.error('Error fetching case count:', error);
        });
    }

    handleBack() {
        debugger;
        if(this.thirdScreen && this.formData.Sample_Asignee__c == 'CTS'){
             this.thirdScreen = false;
             this.middleSecThirScreen = true;
             return;
        }

        if(this.middleSecThirScreen){
            this.secondScreen = true;
        this.middleSecThirScreen = false;

        }else{
            this.secondScreen = true;
        this.thirdScreen = false;

        }
        
    }

    validateFields() {
       // const form = this.template.querySelector('lightning-record-edit-form');
        let allValid=true;
        // if(form){
        //     allValid =  form.reportValidity();
        // }
         const inputfields = this.template.querySelectorAll('lightning-input-field');
            inputfields.forEach(field => {
            if (!field.reportValidity()) {
                allValid = false;
            }
        });
        
        if(!allValid){
             this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please fill all required fields',
                variant: 'error'
            }));
        }
        return allValid;
    }
    

    handleSubmit() {
       debugger;
        if (!this.validateFields()) {
            return;
        }
        const SLIs = this.SLI_List.map((sli) => {
            delete sli.id;
            return sli;
        });

        if(this.caseObj) {
        this.sampleObj = {
                    Case_RecordTypeId__c:this.caseObj.RecordTypeId,
                   
             Case_Request_raised_by__c :this.caseObj.Request_raised_by__c,
                    
                    Case_Request_raised_by__c: this.caseObj.Request_raised_by__c,
                    Case_Region__c: this.caseObj.Region__c,
                    Case_Site_details__c: this.caseObj.Site_details__c,
                    Case_Training_Requested_By__c: this.caseObj.Training_Requested_By__c,
                    Case_Location_of_the_site__c: this.caseObj.Location_of_the_site__c,
                    Case_Visit_Date_Time__c: this.caseObj.Visit_Date_Time__c ,
                    Case_Contact__c: this.caseObj.ContactId,
                    Case_Contact_Phone__c: this.caseObj.ContactPhone,
                    Case_Product_Segement__c: this.caseObj.Product_Segement__c,
                    Case_Product_Sub_Segement__c: this.caseObj.Product_Sub_Segement__c,
                    Case_Area_of_Application__c: this.caseObj.Area_of_Application__c,
                    Case_Other_Area_of_Application__c: this.caseObj.Other_Area_of_Application__c,
                    Size_of_Sample_in_Sqm__c: this.caseObj.Size_of_Sample_in_Sqm__c,
                    Case_Sample_Executed_By__c: this.caseObj.Sample_Executed_By__c,
                    Case_Applicator_Training_Status__c: this.caseObj.Applicator_Training_Status__c,
                    Case_Sample_Approval_status__c: this.caseObj.Sample_Approval_status__c,
                    Case_Is_Material_Available_On_Site_c__c: this.caseObj.Is_Material_Available_On_Site__c,
                    Case_Testing_Category__c:this.caseObj.Testing_Category__c
                };  
            }


        saveSampleData({ recordId: this.recordId, visitId: this.visitId, sampleDemoRec: this.formData, SLIs: this.SLI_List, sampleObj : this.sampleObj})
            .then(result => {
                if (result === 'Success') {
                    this.showToast('Success', 'Sample created successfully!', 'success');
                    this.dispatchEvent(new CustomEvent('close', { detail: { status: 'success' }, bubbles: true, composed: true}));
                    this.handleClose();
                } else {
                    this.showToast('Error', 'Failed to save sample data.', 'error');
                    console.error('Save error result:', result);
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error saving ===>', JSON.stringify(error));
                this.showToast('Error', 'Failed to save sample data.', 'error');
                this.isLoading = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    addRow() {
        ++this.keyIndex;
        var newItem = [{ id: this.keyIndex }];
        this.SLI_List = this.SLI_List.concat(newItem);
    }

    removeRow(event) {
        if (this.SLI_List.length >= 2) {
            this.SLI_List = this.SLI_List.filter(function (element) {
                return parseInt(element.id) !== parseInt(event.target.accessKey);
            });
        }
    }
    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }
    closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
}