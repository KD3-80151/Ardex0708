import { LightningElement, api, track, wire } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import getQuestionnaireAndOppData from '@salesforce/apex/QuestionnaireMasterAndResp.getQuestionnaireAndOppData';
import saveResponses from '@salesforce/apex/QuestionnaireMasterAndResp.saveResponses';
import updateOpp from '@salesforce/apex/QuestionnaireMasterAndResp.updateOpp';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import updateDivisionCode from '@salesforce/apex/OppAddProductController.updateDivisionCode';
import getDivisionCodes from '@salesforce/apex/OppAddProductController.getDivisionCodes';
import getOpportunityDetails from '@salesforce/apex/OppAddProductController.getOpportunityDetails';
import { getObjectInfo } from "lightning/uiObjectInfoApi";
import SAMPLE_OBJECT from "@salesforce/schema/Sample_Demo__c";
import { NavigationMixin } from 'lightning/navigation';
import bootstrapCSS from '@salesforce/resourceUrl/Bootstrap';
import bootstrapSelect from '@salesforce/resourceUrl/BootstrapSelect';
import jquery from '@salesforce/resourceUrl/jQuery';
import { loadStyle, loadScript } from 'lightning/platformResourceLoader';
import getCaseRecordTypes from '@salesforce/apex/QuestionnaireMasterAndResp.getCaseRecordTypes';
import getLoggedInUserDetails from '@salesforce/apex/OppAddProductController.getLoggedInUserDetails';
import getOrderItemProdIds from '@salesforce/apex/OppAddProductController.getOrderItemProdIds';
import getPicklistValuesOfCase from '@salesforce/apex/QuestionnaireMasterAndResp.getPicklistValuesOfCase';
import getCtsPersons from '@salesforce/apex/JourneySampleController.getCtsPersons';  
import getCaseCount from '@salesforce/apex/JourneySampleController.getCaseCount'; 
import { CurrentPageReference } from 'lightning/navigation';

export default class QuestionnaireMasterAndResp extends LightningElement {
    @track isLoggedUserisOppOwner=false;
    @track questionnaires = [];
    @track isLoading = true;
    @track firstScreen = true;
    @track secondScreen = false;
    @track middleSecThirScreen=false;
    @track thirdScreen = false;
    @track showRecordTypes=false;
    @track recordTypes;
    @track selectedrecordTypeId=null;
    @track isNA = true;
    @track priceBookEntries;
    @track pdts;
    @track opp;
    @track compoundShipAddr=[];
    @track selectedShipAddress;
    @track noShipAddr = false;
    @track stateMap;
    @track reverseStateMap;
    @track countryMap;
    @track reverseCountryMap;
    @track isShowModal = false;
    @track recordId;
    @track formData = {};
    @track keyIndex = 0;
    @track SLI_List = [{ id: 0 }];
    @track excludedKeywords = ['Id', 'Created', 'Last', 'System', 'Deleted', 'Clone', 'Currency', 'GeocodeAccuracy', 'Owner', 'Contact__c', 'Latitude', 'Longitude', 'CTS', 'Approval', 'Owner', 'Rejected', 'Stage', 'Ship_To__c', 'Executor__c', 'Ship', 'Lead__c', 'Journey__c', 'Logistic', 'Account', 'To_be_full_filled_by__c', 'Visit', 'Previous_Sample_Dispatch_Date__c','Invoice_Number__c','Status__c'];
    @track requireFields = ['Name', 'Sample_Asignee__c', 'Sample_Required_Date__c','Sample_Dispatch_Date__c','Sample_To_Be_Dispatched__c'];
    @track divisionCodeOptions = [];
    @track divisionCode = '';
    @track contactFilter;
    @track contacts=[];
    @track isLead = false;
      @track department;
        @track proposedDivisioncode;
        @track isOpp = true;
        @track caseType = '';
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

    @track contactOptions = [];
    selectedContact;
    @track contactList =[];

    @track productFilterTestingRecordType;
    @track  productIds;        
    @track oppotunityDetails;
    @track loggedInUserDetails;
    @track caseObj={
                    RecordTypeId:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
                    Status:'New',
                    AccountId:'',
                    Request_raised_by__c:'',
                    Region__c:'',
                    Site_details__c:'',
                    Training_Requested_By__c:'',
                    Location_of_the_site__c:'',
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
                    Testing_Category__c:'',
                    
                };   



        @track sampleObj = {
             Case_RecordTypeId__c:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
             Case_Opportunity__c :'',
             Case_Request_raised_by__c :'',
                    Case_AccountId__c:'',
                    Case_Request_raised_by__c:'',
                    Case_Region__c:'',
                    Case_Site_details__c:'',
                    Case_Training_Requested_By__c:'',
                    Case_Location_of_the_site__c:'',
                    Case_Visit_Date_Time__c:'',
                    Case_Contact__c:'',
                    Case_Contact_Phone__c:'',
                    Case_Product_Segement__c:'',
                    Case_Product_Sub_Segement__c:'',
                    Case_Area_of_Application__c:'',
                    Case_Other_Area_of_Application__c	:'',
                    Size_of_Sample_in_Sqm__c:'',
                    Case_Sample_Executed_By__c:'',
                    Case_Applicator_Training_Status__c:'',
                    Case_Sample_Approval_status__c:'',
                    Case_Is_Material_Available_On_Site_c__c:'',
                    Case_Testing_Category__c:''

        }

    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
            this.loadData();
            this.loadOppOrderItemsProductIds();
        }
    }
    

    // @api set recordId(value) {
    //     this._recordId = value;
    //     this.loadData();
    //     this.loadOppOrderItemsProductIds();
    //     }
        projects = [];
        filteredProjects = [];
        @track searchText = '';
        @track selectedProjectName = '';
        @track isDropdownOpen=false;
        @track selectedProjectId;
        @track dropdownOpen=false;
        @track showMultiDropDown=true;
        @track showSInglDropDown=true;
        @track picklistOne=0;
        @track picklistMulti=0;

        connectedCallback() {
        loadStyle(this, FontAwesome + '/FontAwesome/css/all.min.css')
        .then(() => console.log('Icons loaded'))
        .catch(error => console.error('Error loading styles', error));
        loadStyle(this, bootstrapCSS + '/bootstrap-5.3.5-dist/css/bootstrap.min.css')
        .then(() => console.log('Bootstrap CSS loaded'))
        .catch((error) => console.error('Error loading Bootstrap CSS:', error));
        this.loadData();
    }

    isLibLoaded = false;

    renderedCallback() {
        if (this.isLibLoaded) {
            // Refresh bootstrap-select on every render so UI updates
            const $ = window.jQuery;
            const selectEl = this.template.querySelector('.selectpicker');
            if ($ && selectEl) {
                $(selectEl).selectpicker('refresh');
            }
            return;
        }

        this.isLibLoaded = true;

        Promise.all([
            loadScript(this, jquery + '/jquery-3.7.1.min.js'),
            loadStyle(this, bootstrapSelect + '/BootstrapSelect/bootstrap-select.min.css'),
            loadScript(this, bootstrapSelect + '/BootstrapSelect/bootstrap-select.min.js')
        ])
        .then(() => {
            console.log('Bootstrap-select loaded');
            this.initializeSelectPicker();
        })
        .catch(error => {
            console.error('Error loading bootstrap-select:', error);
        });
    }

    initializeSelectPicker() {
        const $ = window.jQuery;
        const selectEl = this.template.querySelector('.selectpicker');

        if ($ && selectEl) {
            $(selectEl).selectpicker({
                liveSearch: true,
                liveSearchStyle: 'contains',  // 🔑 enables multi-character search
                actionsBox: true,
                width: '100%',
                style: 'btn-light',
                size: 8
            });

            $(selectEl).on('changed.bs.select', () => {
                this.q.answer = $(selectEl).val() || [];
                this.dispatchEvent(new CustomEvent('change', { detail: this.q.answer }));
            });
        }
    }
    handleClearSelection() {
        // Query the select element
        const selectEl = this.template.querySelector('.selectpicker');
        if (selectEl) {
            // Unselect all options
            Array.from(selectEl.options).forEach(opt => opt.selected = false);
            // If using Bootstrap Select, refresh UI
            if ($(selectEl).data('selectpicker')) {
                $(selectEl).selectpicker('refresh');
            }
            // Optionally dispatch a change event here!
        }
    }

    @wire(getCaseRecordTypes)
    wiredCallback({data,error})
    {
        debugger;
        if(data){
            this.recordTypes=data.filter(item=>{
                return item.DeveloperName=='On_site_Testing' || item.DeveloperName=='On_site_Sampling'
            })

            console.log('recordTypes-->'+this.recordTypes);
                const selectedRecordType = this.recordTypes.find(rt => rt.DeveloperName === 'On_site_Sampling');
                this.selectedrecordTypeId = selectedRecordType ? selectedRecordType.Id : null;
               
                this.isTestingRecordType = false;
          this.issamplingRecordType = true;
          this.caseObj.RecordTypeId=this.selectedrecordTypeId;
          
            
            this.onSiteTrainingRecordId=data.find(
                            item => item.DeveloperName == 'On_site_Training'
                        )?.Id;                        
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
    @track getBusinessUnit;
    @track proposedDivisionCode;
    @track selectedProductSegement;
    @track issamplingRecordType=false;
    @track isTestingRecordType=false;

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
          //  this.contactValues=data.contactList.map(item=>({label:item.Name,value:item.Id}));
            this.getBusinessUnit=data.getBusinessUnit.map(item=>({label:item.Name,value:item.Id}));
            this.proposedDivisionCode=data.proposedDivisionCode.map(item=>({label:item.Name,value:item.Id}));
            this.trainingRequestedByValues=data.trainingRequestedByValues.map(item=>({label:item.Name,value:item.Id}));
           
        }else if(error){
            console.log(error);
        }
    }
    get caseType() {
        if (this.issamplingRecordType) {
            return '(On-Site Sampling)';
        } else if (this.isTestingRecordType) {
            return '(On-Site Testing)';
        } else if(this.isDemo){
            return '(On-Site Training)';
        }else{
            return '';
        }
    }

    // @track caseType;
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
            // this.caseType = '(On-site Sampling)';
        }
        if(item.Id==val && item.DeveloperName=='On_site_Testing'){
            this.issamplingRecordType=false;
            this.isTestingRecordType=true;
            // this.caseType = '(On-site Testing)';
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
                    Opportunity__c:this.opportunity.Id,
                    AccountId:this.opportunity.AccountId,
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
                    Testing_Category__c:'',
                    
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
    handleContactChange(event){
        debugger;
        const contactId=event.detail.value;
        this.caseObj.Contact__c=contactId;
    }
    handleTrainingRequestByChange(event){
        debugger;
        const userId=event.detail.value;
        this.caseObj.Training_Requested_By__c=userId;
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
    @track selectedTestingCategory=null;
    @track isPOTTestingCategory=false;
    @track isESDTestingCategory=false;
    @track isOtherTestingCategory=false;
    get combinedCondition() {
        return !this.isPOTTestingCategory && !this.isESDTestingCategory; 
    }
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


























    handleOptionChange(event) {
        const selectedValues = Array.from(event.target.selectedOptions).map(o => o.value);
        console.log('Selected:', selectedValues);
    }
        handleBlur(event){
            debugger;
            this.isDropdownOpen = false; 
            const selectedId = event.target.dataset.id;
            const selectedProject = this.contacts.find(proj => proj.Id === selectedId);
            if (selectedProject) {
                this.selectedProjectName = selectedProject.Name;
                this.searchText = this.selectedProjectName;
                this.selectedProjectId=selectedProject.Id;
                if(this.selectedProjectId!=null){
                    this.isNextDisabled = false;
                }
            }
        }

        handleInputClick() {
            debugger;
            this.isDropdownOpen = true;
            if (!this.searchText) {
            this.filteredContacts = this.contacts;
            }
        }
        handleInputFocus(event) {
        this.isDropdownOpen = true;
       }

        handleSearch(event) {
            debugger;
            this.searchText = event.target.value.toLowerCase();
            if (this.searchText) {
                this.filteredContacts =this.contacts.filter(proj =>
                    proj.Name.toLowerCase().includes(this.searchText)
                );
            } else {
            this.filteredContacts = this.contacts;
            }
            this.isDropdownOpen = true;
        }
        handleSearchInput(event) {
            const qId = event.target.dataset.id;
            const searchValue = event.target.value.toLowerCase();

            this.questionnaires = this.questionnaires.map(q => {
                if (q.Id !== qId) return q;

                const filteredOptions = q.options.filter(opt =>
                    opt.label.toLowerCase().includes(searchValue)
                );

                return {
                    ...q,
                    searchText: searchValue,
                    filteredOptions
                };
            });
        }

        handleSelectProjects(event) {
            debugger
            if(event!=undefined){
                const selectedId = event.target.dataset.id;
            const selectedProject = this.contacts.find(proj => proj.Id === selectedId);
            if (selectedProject) {
                this.selectedProjectName = selectedProject.Name;
                this.searchText = this.selectedProjectName;
                this.selectedProjectId=selectedProject.Id;
                const index = event.target.dataset.index;
                this.questionnaires[index].answer = selectedProject.Id;
                this.isDropdownOpen = false; 
            }
            }
            this.isDropdownOpen = false; 
        }

        connectedCallback() {
            debugger
            window.addEventListener('click', this.handleOutsideClick.bind(this));
        }

        disconnectedCallback() {
            debugger
            window.removeEventListener('click', this.handleOutsideClick.bind(this));
        }

        handleOutsideClick(event) {
            if(!this.isDropdownOpen){
                if (!this.template.contains(event.target)) {
                    this.isDropdownOpen = false;
                }
            }
        }

        @track prodStage;      
        loadData() {
            debugger;
            this.loadOpportunityDetails();
            getQuestionnaireAndOppData({ opportunityId: this.recordId })
                .then(result => {
                    debugger;
                    console.log('projectValues -->'+result.filteredProjectFields);
                    this.isLoggedUserisOppOwner=result.isLoggedUserisOppOwner;
                    this.prodStage = result.opp?.Project__r?.Project_Stage__c || null;
                    this.department = result.opp?.Account?.Business_Unit__c || null;
                    this.proposedDivisioncode = result.opp?.Account?.Proposed_division_code__c || null;

                    this.contactList = result.contacts;
                    this.contactValues;
                    this.contactValues=this.contactList.map(item=>({label:item.Name,value:item.Id}));
                    this.priceBookEntries = result.priceBookEntries;
                    this.opp = result.opp;
                    this.contactFilter = {
                        criteria: [
                            {
                                fieldPath:'AccountId',
                                operator: 'eq',
                                value: this.opp.AccountId
                            }
                        ]
                    };
                    this.contacts=result.contacts;
                    this.filteredContacts = result.contacts;
                    this.pdts = result.pdts;
                    this.stateMap = result.stateMap;
                    this.reverseStateMap = Object.entries(this.stateMap).reduce((acc, [key, value]) => {
                        acc[value] = key;
                        return acc;
                    }, {});
                    this.countryMap = result.countryMap;
                    this.reverseCountryMap = Object.entries(this.countryMap).reduce((acc, [key, value]) => {
                        acc[value] = key;
                        return acc;
                    }, {});
                    if (result.shipAddresses.length > 0) {
                        this.compoundShipAddr = result.shipAddresses;
                        this.shipAddresses = result.shipAddresses.map(addr => {
                            let shipAddr = addr.address;
                            let formattedShipAddr = shipAddr
                                ? [
                                    shipAddr.street,
                                    shipAddr.city,
                                    shipAddr.state,
                                    shipAddr.postalCode,
                                    shipAddr.country
                                ]
                                    .filter(part => part)
                                    .join(', ')
                                : '';
                            console.log('formattedShipAddr ---> ' + formattedShipAddr);
                            return {
                                Id: addr.Id,
                                address: formattedShipAddr,
                                selected: true,
                                sorceOfAddress: 'Opportunity'
                            }
                        });

                    }
                    this.selectedShipAddress = this.shipAddresses[0];
                    this.caseObj.Region__c = result.shipAddresses[0] ? result.shipAddresses[0].state 
                        ? result.shipAddresses[0].state 
                        : '' : '';

                        let addr;

                    if (typeof this.selectedShipAddress === 'string') {

                        addr = JSON.parse(this.selectedShipAddress);
                    } else {
                        addr = this.selectedShipAddress;
                    }

                    console.log('addr--->', addr);
                    console.log('Parsed Address Object:', addr);
                    this.caseObj.Location_of_the_site__c = `${addr.street || ''}, ${addr.state || ''}, ${addr.postalCode || ''}, ${addr.country || ''}`;




                   if (result.opp) {
                        const opp = result.opp; // single opportunity
                        console.log('opp==>'+opp);
                       

                        // ✅ Check if project address fields are available
                        if (
                           
                            (opp.Project__r.Project_Location__Street__s ||
                                opp.Project__r.Project_Location__City__s ||
                                opp.Project__r.Project_Location__StateCode__s ||
                                opp.Project__r.Project_Location__PostalCode__s ||
                                opp.Project__r.Project_Location__CountryCode__s)
                        ) {
                            const projectAddressParts = [
                                opp.Project__r.Project_Location__Street__s,
                                opp.Project__r.Project_Location__City__s,
                                opp.Project__r.Project_Location__StateCode__s,
                                opp.Project__r.Project_Location__PostalCode__s,
                                opp.Project__r.Project_Location__CountryCode__s
                            ].filter(part => part);

                            this.compoundShipAddr.push({
                                Id:opp.Project__c,
                                address:{
                                    street:opp.Project__r.Project_Location__Street__s,
                                    city:opp.Project__r.Project_Location__City__s,
                                    state:opp.Project__r.Project_Location__StateCode__s,
                                    postalCode:opp.Project__r.Project_Location__PostalCode__s,
                                    country:opp.Project__r.Project_Location__CountryCode__s
                                }
                            })

                            const formattedProjectAddress = projectAddressParts.join(', ');

                            const projectAddressObj = {
                                Id: opp.Project__c,
                                address: formattedProjectAddress,
                                selected: false, // not selected by default
                                sorceOfAddress: 'Project'
                            };

                            if (!this.shipAddresses) {
                                this.shipAddresses = [];
                            }

                            this.shipAddresses.push(projectAddressObj);
                            console.log('✅ Project Address Added:', JSON.stringify(projectAddressObj));
                        }
                    }




                    if(result.associateAccountAddress && result.associateAccountAddress.length > 0){
                         const associatedAddresses = result.associateAccountAddress.map(acc => {
                        let formattedAddr = [
                            acc.Account__r?.ShippingStreet,
                            acc.Account__r?.ShippingCity,
                            acc.Account__r?.ShippingState,
                            acc.Account__r?.ShippingPostalCode,
                            acc.Account__r?.ShippingCountry
                        ]
                            .filter(part => part)
                            .join(', ');

                        console.log('associatedAddress ---> ' + formattedAddr);

                         this.compoundShipAddr.push({
                                Id:acc.Id,
                                address:{
                                    street:acc.Account__r?.ShippingStreet,
                                    city:acc.Account__r?.ShippingCity,
                                    state:acc.Account__r?.ShippingState,
                                    postalCode:acc.Account__r?.ShippingPostalCode,
                                    country:acc.Account__r?.ShippingCountry
                                }
                            })
                        

                        return {
                            Id: acc.Id,
                            address: formattedAddr,
                            selected: false, // not selected by default
                            sorceOfAddress: 'Associated Account'
                        };
                    });

                    // ✅ Push associated addresses into shipAddresses
                    if (!this.shipAddresses) {
                        this.shipAddresses = [];
                    }

                    this.shipAddresses.push(...associatedAddresses);
                    console.log('this.shipAddresses==>'+this.shipAddresses);
                    }
                  
                    
                    if (this.shipAddresses && this.shipAddresses.length > 0) {
                        const uniqueMap = new Map();
                        this.shipAddresses.forEach(addr => {
                            uniqueMap.set(addr.address, addr);
                        });
                        this.shipAddresses = Array.from(uniqueMap.values());

                        this.shipAddresses=this.shipAddresses.map((item,index)=>{
                            if(index==0){
                                return {
                                    ...item,selected:true
                                }
                            }else{
                                return {
                                    ...item,selected:false
                                }
                            }
                        })
                    }
                     const selected = this.compoundShipAddr.find(addr => addr.Id === this.shipAddresses[0].Id);
                    if (selected) {
                        this.selectedShipAddress = selected.address;
                        this.getCtsPersons(this.selectedShipAddress.postalCode);
                        this.caseObj.Region__c = this.selectedShipAddress ? this.selectedShipAddress.state 
                                ? this.selectedShipAddress.state 
                                : '' : '';
                        console.log('Selected Shipping Address:', JSON.stringify(this.selectedShipAddress));
                    }

                    console.log('Final shipAddresses ==> ' + JSON.stringify(this.shipAddresses));

                    this.questionnaires = result.questionResponse.map((q, i) => {
                        let answerArray = q.fieldType === 'Picklist (Multi-Select)'
                            ? (q.answer || '').split(',').map(val => val.trim()).filter(Boolean)
                            : q.answer;

                            
                        
                            console.log('result.filteredProjectFields-->'+result.filteredProjectFields);

                            

                            let options;
                            let input = result.filteredProjectFields; // e.g. '["Pre-tendering","Post-tendering","Execution"]' or 'Pre-tendering,Post-tendering,Execution'
                            let parsedValues;

                            try {
                                parsedValues = Array.isArray(input) ? input : JSON.parse(input);
                            } catch (e) {
                                parsedValues = typeof input === 'string' ? input.split(',') : [];
                            }
                            let finalString = parsedValues.join(',');

                            if (q.question === 'What is the stage of the project?') {
                                options = q.fieldType === 'Picklist (Multi-Select)'
                                    ? this.contacts.map(c => ({ label: c.Name, value: c.Id }))
                                    : this.getOptions(finalString);
                                    answerArray = this.prodStage;
                            } else {
                                options = q.fieldType === 'Picklist (Multi-Select)'
                                    ? this.contacts.map(c => ({ label: c.Name, value: c.Id }))
                                    : this.getOptions(q.picklistValues);

                                    
                            }


                            console.log('options --> ', options);

                            
                        // const options = q.fieldType === 'Picklist (Multi-Select)'
                        // ? this.contacts.map(c => ({ label: c.Name, value: c.Id }))
                        // : this.getOptions(q.picklistValues);


                        


                        


                        if(q.fieldType==='Lookup Relationship'){
                            const curr=this.contacts.length>0?this.contacts.find(c=>c.Id===q.answer):null;
                            if(curr){
                                this.searchText=curr.Name;
                            }                           
                        }
                        const selectedSet = new Set(answerArray || []);
                        if (q.question == 'Is training/sampling required?') {
                            this.isNA = q.answer == 'NA' ? true : q.answer == '' ? true : false;
                        }
                        return {
                            srNo: i + 1,
                            Id: q.masterId,
                            Name: q.name,
                            Question__c: q.question,
                            required: q.required,
                            answer: answerArray,
                            fieldType: q.fieldType,
                            isInput: q.fieldType !== 'Lookup Relationship' && q.fieldType !== 'Picklist (Multi-Select)' && q.fieldType !== 'Picklist',
                            isLookup: q.fieldType === 'Lookup Relationship',
                            isPicklist: q.fieldType === 'Picklist',
                            isMultiPicklist: q.fieldType === 'Picklist (Multi-Select)',
                            lookupObject: q.lookupObject,
                            responseId: q.responseId || null,
                            isOpen: false,
                            dropdownClass: 'slds-combobox slds-dropdown-trigger slds-dropdown-trigger_click',
                            selectedLabel: selectedSet.size > 0 
                            ? options
                                .filter(opt => selectedSet.has(opt.value))
                                .map(opt => opt.label)
                                .join(', ')
                            : 'Select Options',

                            options: options.map(opt => ({
                            label: opt.label,
                            value: opt.value,
                            selected: selectedSet.has(opt.value),
                            class: `slds-media slds-listbox__option slds-listbox__option_plain slds-media_small ${selectedSet.has(opt.value) ? 'slds-is-selected' : ''}`
                        })),
                        filteredOptions: options.map(opt => ({
                            label: opt.label,
                            value: opt.value,
                            selected: selectedSet.has(opt.value),
                            class: `slds-media slds-listbox__option slds-listbox__option_plain slds-media_small ${selectedSet.has(opt.value) ? 'slds-is-selected' : ''}`
                        }))

                        };
                    });
                    this.isLoading = false;

                    console.log('questionnaires==>'+this.questionnaires);

                   

            

                    
                })
                .catch(error => {
                    console.error(error);
                    this.showToast('Error', 'Failed to load questionnaires', 'error');
                    this.isLoading = false;
                });
        }
        loadOppOrderItemsProductIds(){
            debugger;
            getOrderItemProdIds({oppId:this.recordId})
            .then(result=>{
                if(result){
                    let ids = result.replace(/^"|"$/g, '')      
                            .replace(/;+$/,'')           
                            .split(';')                  
                            .filter(Boolean);            

                    this.productIds = ids;
                    this.productFilterTestingRecordType = {
                                    criteria: [
                                                {
                                                    fieldPath:'Id',
                                                    operator: 'in',
                                                    value: this.productIds
                                                }
                                            ]
                                }                                 
                }
            }).catch(error=>{
                console.error(error);
                this.showToast('Error', 'Failed to load order item product ids', 'error');
            })
        }

        get recordId() {
            return this.recordId;
        }

        getOptions(value) {
            if (!value) return [];
            return value.split(',').map(v => ({ label: v.trim(), value: v.trim() }));
        }

        handleSelect(event) {
            debugger;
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
                 let addr;

                    
                if (typeof this.selectedShipAddress === 'string') {
                  
                    addr = JSON.parse(this.selectedShipAddress);
                } else {
                   
                    addr = this.selectedShipAddress;
                }

                console.log('addr--->', addr);

                // Build formatted address safely
                this.caseObj.Location_of_the_site__c = `${addr.street || ''}, ${addr.state || ''}, ${addr.postalCode || ''}, ${addr.country || ''}`;
                this.getCtsPersons(addr.postalCode);
            }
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
                console.log('this.casePersonOptions-->'+this.casePersonOptions);
                this.error = undefined;
            })
            .catch(error => {
                this.error = error;
                this.casePersonOptions = [];
                
            });
    }

        showlooupConsDropdown(event){
            if(this.picklistOne!=0){
            this.isDropdownOpen=!(this.isDropdownOpen);
            this.showSInglDropDown=true;
            this.showMultiDropDown=false;
            }
            this.picklistOne=this.picklistOne+1;
            this.showSInglDropDown=true;
            this.showMultiDropDown=false;

        }
        hiddenDropDowns(event){
            this.showMultiDropDown=false;
            this.showSInglDropDown=false;
            this.picklistOne=0;
            this.handleDropdownClick();
        }
        @track isDemo=false;
        @track onSiteTrainingRecordId;
        handleInputChange(event) {
            debugger;
            const ident = event.target.dataset.key;
            const index = event.target.dataset.index;
            if (ident === 'Question') {
                const fieldType = this.questionnaires[index].fieldType;
                this.questionnaires[index].answer = fieldType === 'Lookup Relationship'
                    ? event.detail.recordId
                    : event.detail.value;
                if (this.questionnaires[index].Question__c == 'Is training/sampling required?' && this.questionnaires[index].answer != 'NA') {
                    this.isNA = false;
                    if(this.questionnaires[index].answer =='Sampling' || this.questionnaires[index].answer =='Training'){
                        this.showRecordTypes=true;
                        this.isDemo=false;
                        this.selectedrecordTypeId=null;
                        this.recordTypes=this.recordTypes.map(item=>{
                            return {
                                ...item,
                                selected: false
                            }
                        })
                        if(this.questionnaires[index].answer =='Training'){
                            this.isNotCTS=false;
                            this.isDemo=true;
                            this.selectedrecordTypeId =this.onSiteTrainingRecordId;
                            this.isTestingRecordType=false;
                            this.issamplingRecordType=false;
                            // this.caseType='(On-Site Training)';
                        }else{
                             this.issamplingRecordType=true;
                              this.isTestingRecordType=false;
                        }
                    }
                    else{
                        this.showRecordTypes=false;
                        this.isDemo=false;
                        this.isNotCTS=true;
                        
                    }
                } else if (this.questionnaires[index].Question__c == 'Is training/sampling required?' && this.questionnaires[index].answer == 'NA') {
                    this.isNA = true;
                }
            } else if (ident === 'SLI') {
                const field = event.target.fieldName ? event.target.fieldName : event.target.name;
                if (this.priceBookEntries == undefined || this.priceBookEntries.length == 0) {
                    this.showToast('Warning', 'Please populate Division code on Opportunity or check whether pricebook available for that division code before selecting product.', 'warning');
                    return;
                }
                if (field == 'Product__c') {
                    const pdtId = event.detail.recordId;
                    this.SLI_List[index].Product__c = pdtId;
                //  this.SLI_List[index].Quantity_Unit_Of_Measure__c = (pdtId != undefined && pdtId != '') ? this.pdts.find(pdt => pdt.Id == pdtId).QuantityUnitOfMeasure : '-';

                    if (this.priceBookEntries.find(pbe => pbe.Product2Id == pdtId) != undefined) {
                        this.SLI_List[index].ProductCode = (pdtId != undefined && pdtId != '') ? this.priceBookEntries.find(pbe => pbe.Product2Id == pdtId).Product2.ProductCode : '';
                        this.SLI_List[index].List_Price__c = (pdtId != undefined && pdtId != '') ? this.priceBookEntries.find(pbe => pbe.Product2Id == pdtId).UnitPrice : 0;
                        this.SLI_List[index].Total_Price__c = this.SLI_List[index].Quantity__c ? (this.SLI_List[index].Quantity__c * this.SLI_List[index].List_Price__c) : 0;
                        this.SLI_List[index].UOM__c =   this.pdts.find(prod => prod.Id === pdtId)?.QuantityUnitOfMeasure ?? 'None';
                       
                    }else{
                        this.SLI_List[index].ProductCode = '';
                         this.SLI_List[index].List_Price__c = 0;
                          this.SLI_List[index].Total_Price__c = 0;
                           this.SLI_List[index].UOM__c = 'None';
                    }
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

        handleDropdownClick(event) {
            debugger;
            this.showSInglDropDown=false;
            this.showMultiDropDown=true;
            this.picklistOne=0;
            if(event==undefined){
               this.questionnaires = this.questionnaires.map(q => {               
                return { ...q, isOpen: false, dropdownClass: this.getDropdownClass(false) };                
            }); 
            }else{
            const id = event.currentTarget.dataset.id;
            this.questionnaires = this.questionnaires.map(q => {
                if (q.Id === id) {
                    return { ...q, isOpen: !q.isOpen, dropdownClass: this.getDropdownClass(!q.isOpen) };
                } else {
                    return { ...q, isOpen: false, dropdownClass: this.getDropdownClass(false) };
                }
            });
        }
            
        }
        

    handleOptionClick(event) {
        const qId = event.currentTarget.dataset.id;
        const selectedValue = event.currentTarget.dataset.value;

        this.questionnaires = this.questionnaires.map(q => {
            if (q.Id !== qId) return q;

            const answerSet = new Set(q.answer || []);

            if (answerSet.has(selectedValue)) {
                answerSet.delete(selectedValue);
            } else {
                answerSet.add(selectedValue);
            }

            // Update options with selected classes
            const updatedOptions = q.options.map(opt => ({
                ...opt,
                selected: answerSet.has(opt.value),
                class: `slds-media slds-listbox__option slds-listbox__option_plain slds-media_small ${answerSet.has(opt.value) ? 'slds-is-selected' : ''}`
            }));

            // Update filteredOptions as well (so search view also updates)
            const updatedFiltered = updatedOptions.filter(opt =>
                opt.label.toLowerCase().includes(q.searchText || '')
            );

           return {
    ...q,
    answer: Array.from(answerSet),
    selectedLabel: answerSet.size > 0
        ? updatedOptions
            .filter(opt => answerSet.has(opt.value))
            .map(opt => opt.label)
            .join(', ')
        : 'Select Options',
    options: updatedOptions,
    filteredOptions: updatedFiltered
};

        });
    }

    getDropdownClass(isOpen) {
        return `slds-combobox slds-dropdown-trigger slds-dropdown-trigger_click ${isOpen ? 'slds-is-open' : ''}`;
    }

    validateFields() {
        debugger;
        let allValid=true;
        const inputfields = this.template.querySelectorAll('lightning-input, lightning-combobox');
            inputfields.forEach(field => {
            if (!field.reportValidity()) {
                allValid = false;
            }
        });

        this.questionnaires.forEach(q => {
            if (q.isMultiPicklist && q.required) {
                const hasAnswer = Array.isArray(q.answer) && q.answer.length > 0;
                if (!hasAnswer) {
                    allValid = false;
                }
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

    handleNext() {
        debugger;
        if (!this.validateFields()) {
            this.isLoading = false;
            return;
        }
        const childForm = this.template.querySelector('c-generic-dynamic-record-form');
        if (childForm && !childForm.validate()) {
            return; // stop navigation
        }

         if(this.formData.Sample_Asignee__c == 'CTS' && !this.formData['Case_no__c']){
            this.showToast('Error', 'Please fill the Case owner', 'error');
             return;
        }
        if (this.firstScreen == true) {
            this.firstScreen = false;
            this.secondScreen = true;
            this.middleSecThirScreen=false;
            this.thirdScreen = false;
            if(this.questionnaires[3].answer=='Sampling'){
                this.showRecordTypes=true;
            }else if(this.questionnaires[3].answer=='Training'){
                this.showRecordTypes=false;
                this.isDemo=true;
                this.selectedrecordTypeId=this.onSiteTrainingRecordId;
            }
        } else if (this.secondScreen == true) {
            // if((this.formData.Sample_Dispatch_Date__c != undefined || this.formData.Sample_Dispatch_Date__c != "" || this.formData.Sample_Dispatch_Date__c != null) 
            //     && (this.formData.Sample_Required_Date__c != undefined || this.formData.Sample_Required_Date__c != "" || this.formData.Sample_Required_Date__c != null)) {
            //         if(this.formData.Sample_Dispatch_Date__c > this.formData.Sample_Required_Date__c){
            //             this.showToast('Error', 'Sample Required Date cannot be less than Sample Dispatch Date!', 'error');
            //             return;
            //         }
            //     }
            if(this.selectedShipAddress==null || this.selectedShipAddress==undefined){
                this.showToast('Error', 'Please Select Shipping Address.', 'error');
                return;
            }
            this.firstScreen = false;
            this.secondScreen = false;
            this.middleSecThirScreen = true;
            if(this.isDemo == true){
                this.issamplingRecordType = false;
                this.isTestingRecordType = false;
            }else{
                this.isDemo = false;
                this.issamplingRecordType = true;
                 this.isTestingRecordType = false;
            }
            
            this.thirdScreen=false;
            if(this.isNotCTS){
                this.middleSecThirScreen=false;
                this.firstScreen=false;
                this.thirdScreen=true;
            }
           
            this.caseObj={
                    RecordTypeId:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
                    Status:'New',
                    Opportunity__c:this.opportunity.Id,
                    AccountId:this.opportunity.AccountId,
                    Request_raised_by__c:this.loggedInUserDetails.Id,
                    Region__c: this.selectedShipAddress ? this.selectedShipAddress.state 
                            ? this.selectedShipAddress.state 
                            : '' : '',
                    Site_details__c:'',
                    Location_of_the_site__c:'',
                    Visit_Date_Time__c:'',
                    ContactId:'',
                    ContactPhone:'',
                    Training_Requested_By__c:'',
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
        else if(this.middleSecThirScreen==true){

          
       
          if(this.isDemo = true){
                            
                this.selectedrecordTypeId = this.onSiteTrainingRecordId;
          }else{
             this.selectedrecordTypeId = this.recordTypes.find(rt => rt.DeveloperName === 'On_site_Sampling');
          }
             this.caseObj.RecordTypeId=this.selectedrecordTypeId;
          
         
            if(this.selectedrecordTypeId==null || this.selectedrecordTypeId==undefined ){
                this.showToast('Error', 'Please Select Record Type.', 'error');
                return;
            }
            if(this.caseObj.Visit_Date_Time__c=='' || this.caseObj.Visit_Date_Time__c==null){
                this.showToast('Error', 'Please Select Valid Visit Date Time.', 'error');
                return;
            }
            this.firstScreen=false;
            this.secondScreen=false;
            this.middleSecThirScreen=false;           
            this.thirdScreen=true;
        }
        if(this.showRecordTypes==false && this.isDemo==false){
            this.firstScreen=false;
            this.secondScreen=false;
            this.thirdScreen=true;
        }
    }

    handleBack() {
        debugger
        if (this.secondScreen == true) {
            this.firstScreen = true;
            this.secondScreen = false;
            this.thirdScreen = false;
        } else if (this.thirdScreen) {
            if(this.isNotCTS){
                this.middleSecThirScreen=false;
                this.firstScreen=false;
                this.secondScreen=true;
                this.thirdScreen=false;
            }else{
            this.firstScreen = false;
            this.secondScreen = false;
            this.middleSecThirScreen = true;
            this.thirdScreen = false;
            }
            
        }else if(this.middleSecThirScreen==true){
            this.firstScreen=false;
            this.secondScreen=true;
            this.middleSecThirScreen=false;
            this.thirdScreen=false;
            this.caseObj={
                    RecordTypeId:this.selectedrecordTypeId ? this.selectedrecordTypeId : null,
                    Status:'New',
                    Opportunity__c:this.opportunity.Id,
                    AccountId:this.opportunity.AccountId,
                    Request_raised_by__c:this.loggedInUserDetails.Id,
                    Region__c: this.selectedShipAddress ? this.selectedShipAddress.state 
                            ? this.selectedShipAddress.state 
                            : '' : '',
                    Site_details__c:'',
                    Location_of_the_site__c:'',
                    Visit_Date_Time__c:'',
                    ContactId:'',
                    ContactPhone:'',
                    Product_Segement__c:'',
                    Training_Requested_By__c:'',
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

    }
    @track isNotCTS=false;
    handleFormChange(event) {
        debugger;
        this.formData = event.detail.formData;
        if(this.formData.Sample_Asignee__c=='CTS'){
            this.isNotCTS=false;            
            this.showRecordTypes=true;
        }
        else{
            this.showRecordTypes=false;
            this.isNotCTS=true;
        }
        console.log('Form Data from Child:', this.formData);
    }

    handleSubmit() {
        this.isLoading = true;
        if (!this.validateFields()) {
            this.isLoading = false;
            return;
        }
        if (this.formData) {
            debugger;
        }
        if (this.selectedShipAddress) {
            this.formData['Ship_To__Street__s'] = this.selectedShipAddress.street || '';
            this.formData['Ship_To__City__s'] = this.selectedShipAddress.city || '';
            if (this.selectedShipAddress.state && this.selectedShipAddress.state.length === 2 && this.reverseStateMap[this.selectedShipAddress.state]) {
                this.formData['Ship_To__StateCode__s'] = this.selectedShipAddress.state;
            } else {
                this.formData['Ship_To__StateCode__s'] = this.stateMap[this.selectedShipAddress.state] || '';
            }
            this.formData['Ship_To__PostalCode__s'] = this.selectedShipAddress.postalCode || '';
            if (this.selectedShipAddress.country && this.selectedShipAddress.country.length === 2 && this.reverseCountryMap[this.selectedShipAddress.country]) {
                // User entered state code directly
                this.formData['Ship_To__CountryCode__s'] = this.selectedShipAddress.country;
            } else {
                // User entered state name, map it to code
                this.formData['Ship_To__CountryCode__s'] = this.countryMap[this.selectedShipAddress.country] || '';
            }
        }
        const payload = this.questionnaires
            .filter(q => {
                if (Array.isArray(q.answer)) {
                    return q.answer.length > 0;
                }
                return q.answer && q.answer.trim() !== '';
            })
            .map(q => ({
                responseId: q.responseId || null,
                question: q.Question__c,
                masterId: q.Id,
                answer: Array.isArray(q.answer) ? q.answer.join(',') : String(q.answer)
            })).map(q => {
        if (q.fieldType === 'Picklist' && q.selectedProjectId != null) {
            return {
                responseId: q.responseId || null,
                question: q.Question__c,
                masterId: q.Id,
                answer:this.selectedProjectId
            };
        };
        return q; 
    });

        const SLIs = this.SLI_List.map((sli) => {
            delete sli.id;
            return sli;
        })
        if(this.isNotCTS){
            this.caseObj=null;
        }

        
        if(this.caseObj) {
        this.sampleObj = {
                    Case_RecordTypeId__c:this.caseObj.RecordTypeId ? this.caseObj.RecordTypeId : null,
                    Case_Opportunity__c :this.caseObj.Opportunity__c,
             Case_Request_raised_by__c :this.caseObj.Request_raised_by__c,
                    Case_AccountId__c: this.caseObj.AccountId,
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
            if(this.isNA){
                this.formData = null;
            }
        saveResponses({ opportunityId: this.recordId, questionResponses: payload, sampleDemoRec: this.formData, SLIs: this.SLI_List,sampleObj:this.sampleObj })
            .then(result => {
                if (result.status === 'Success') {
                    if(result.nextStage != '') {
                        updateOpp({oppId: this.recordId, nextStage: result.nextStage})
                        .then(result1 => {
                            if(result1 == 'Success') {
                                this.showToast('Success', 'Responses saved successfully!', 'success');
                                this.dispatchEvent(new CloseActionScreenEvent());
                                this.dispatchEvent(new CustomEvent('close'));
                                this.closeQuickAction();
                            }
                        })
                        .catch(error1 => {
                            console.error('Error saving ===>', JSON.stringify(error1));
                            this.showToast('Error', 'Failed to save responses.', 'error');
                            this.isLoading = false;
                        })
                    }
                    else{
                        this.showToast('Success', 'Responses saved successfully!', 'success');
                        this.dispatchEvent(new CloseActionScreenEvent());
                        this.dispatchEvent(new CustomEvent('close'));
                        this.closeQuickAction();
                    }
                } else {
                    this.showToast('Error', 'Failed to save responses.', 'error');
                    console.error('Save error result:', result);
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error saving ===>', JSON.stringify(error));
                this.showToast('Error', 'Failed to save responses.', 'error');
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

    @track hasDivisionCode = false;
    loadOpportunityDetails() {
        debugger;
        getOpportunityDetails({ opportunityId: this.recordId })
            .then(result => {
                this.opportunity = result;
                this.caseObj.AccountId=this.opportunity.AccountId;
                this.caseObj={...this.caseObj,Opportunity__c:result.Id};
                this.oppotunityDetails=result;
                this.hasDivisionCode = (result.Division_Code__c) ? true : false;
                if (!this.hasDivisionCode) {
                    this.getAllPicklistValues();
                    this.isShowModal = true;
                } else {
                    this.divisionCode = result.Division_Code__c;
                }
            })
            .catch(error => {
                console.error('Error fetching Opportunity:', error);
            });
    }

    getAllPicklistValues() {
        debugger;
        getDivisionCodes({ recordId: this.recordId })
            .then(result => {
                if (result) {
                    this.divisionCodeOptions = result.split(';').map(item => {
                        return { label: item, value: item };
                    });
                } else {
                    alert('No Division codes found on Parent Account.')
                    // this.divisionCodeOptions = [{ label: '--None--', value: '' }];
                }
            })
            .catch(error => {
                console.error('Error==>' + error);
            });
    }

    handleChangeDivision(event) {
        this.divisionCode = event.detail.value;
    }

    hideModalBox() {
        debugger;
        if (this.divisionCode == null || this.divisionCode == '') {
            this.showToast('Error', 'Please Select Division Code', 'error');
            return;
        }
        updateDivisionCode({ opportunityId: this.recordId, divisionCode: this.divisionCode })
            .then(() => {
                this.opportunity.Division_Code__c = this.divisionCode;
                this.loadData();
                this.showToast('Success', 'Division Code Updated Successfully', 'success');
            })
            .catch(error => {
                console.error('Error updating Division Code:', error);
                return;
            });
        this.isShowModal = false;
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