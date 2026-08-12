import { LightningElement, track, api, wire } from 'lwc';
import getleadDetails from '@salesforce/apex/convertJourneyController.getleadDetails';
import getAllPickListVal from '@salesforce/apex/convertJourneyController.getAllPickListVal';
import createAccountRecord from '@salesforce/apex/convertJourneyController.createAccountRecord';
import getProjectDetails from '@salesforce/apex/convertJourneyController.getProjectDetails';
import createNewAccount from '@salesforce/apex/convertJourneyController.createNewAccount';
import checkForAccApproval from '@salesforce/apex/convertJourneyController.checkForAccApproval';
import getFieldDependencies from '@salesforce/apex/convertJourneyController.getFieldDependencies';
import getAllProjects from '@salesforce/apex/convertJourneyController.getAllProjects';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CurrentPageReference } from 'lightning/navigation';
import getFieldDependencies1 from '@salesforce/apex/NavigateToNewOppController.getFieldDependencies';
import getAllPickListValForAddress from '@salesforce/apex/NavigateToNewOppController.getAllPickListValForAddress';
import getFieldCountryDependencies from '@salesforce/apex/NavigateToNewOppController.getFieldCountryDependencies';




export default class Convertlead extends NavigationMixin(LightningElement) {
    @api recordId;
    @track visitId = '';
    @track leadDetails = {};
    @track isShowModal = false;
    @track oppDetails = [];
    @track oppRec = {Type : 'Domestic'};
    @track disableOppModal = false;
    @track accDetails = [];
    @track billAddress;
    @track countryMap;
    @track stateMap;
    @track noBillAddr = false;
    @track noShipAddr = false;
    @track shipAddress = [];
    @track showCreateNewOrg = false;
    @track showCreateNewProject = false;
    @track showNoAccRecMsg = false;
    @track disableCreateNewOrgBtn = false;
    @track disableCreateNewProjBtn = false;
    @track accRec = {};
    @track projectRec = {};
    @track showAccPopup = true;
    @track accountSelected = true;
    @track searchOppKey = '';
    @track isShowReminderPopup = false;
    @track paginatedOppRecs = [];
    @track mainPaginatedOpps = [];
    @track selectedAccountId;
    @track disableUseSelectedAcc = true;
    @track disableUseSelectedProj = true;
    @track hasLead = false;
    @track showProjectPopup = false;
    @track finalPaginatedProjects = [];
    @track isProjectAddr = false;
    @track addrId = null;
    @track shippingCountryOptions = [];
    @track shippingCountryCode = '';
    @track shippingStateOptions = [];
    @track stateMaps = [];
    @track shippingStateCode;
     ObjectByFieldAddress = {
        Billing_Address__CountryCode__s: 'Opportunity',
        Shipping_Address__CountryCode__s: 'Opportunity',
        Billing_Address__StateCode__s: 'Opportunity'
    };
    getAllPicklistValues1() {
        debugger;
        getAllPickListValForAddress({ ObjectByField: this.ObjectByFieldAddress })
            .then(result => {
                debugger;
                console.log(' result ===> ' + JSON.stringify(result));
                // this.billingCountryOptions = (result['Billing_Address__CountryCode__s']);
                this.shippingCountryOptions = (result['Shipping_Address__CountryCode__s']);
                // this.defaultCountryOptions = (result['Billing_Address__StateCode__s']);
                // if (this.compoundBillAddr) {
                //     const billing = this.compoundBillAddr;
                //     this.billingStreet = billing.street || '';
                //     this.billingCity = billing.city || '';
                //     this.billingPostalCode = billing.postalCode || '';
                //     this.billingCountryCode = this.billingCountryOptions.find(opt => opt.label === billing.country)?.value || '';
                //     this.getDependantPicklists('Billing_Address__CountryCode__s', 'Billing_Address__StateCode__s', 'billing');
                // }

                // if (this.selectedShipAddress) {
                //     const shipping = this.selectedShipAddress;
                //     this.shippingStreet = shipping.street || '';
                //     this.shippingCity = shipping.city || '';
                //     this.shippingPostalCode = shipping.postalCode || '';
                //     this.shippingCountryCode = shipping.country;
                //     this.
                //  = shipping.state;
                    // this.shippingCountryCode = this.shippingCountryOptions.find(opt => opt.label === 'India')?.value || '';
                    // this.shippingStateCode = this.shippingStateOptions.find(opt => opt.label === shipping.state)?.value || '';
                    this.getDependantPicklists('Shipping_Address__CountryCode__s', 'Shipping_Address__StateCode__s', 'shipping');
                        // this.shippingStateCode = this.getStateLabel(shipping.country,shipping.state);
                // }
            })
            .catch(error => {
                console.error('Error==>' + error);
            });
    }
     getDependantPicklists(controllingField, dependentField, type) {
        debugger;
        getFieldDependencies1({ objectName: 'Opportunity', controllingField: controllingField, dependentField: dependentField })
            .then(result => {
                let countryCode, countryLabel, targetOptions;

                // if (type === 'billing') {
                //     countryCode = this.billingCountryCode;
                //     countryLabel = this.getCountryLabel(countryCode, this.billingCountryOptions);
                //     targetOptions = countryLabel ? result[countryLabel] : [];
                //     this.billingStateOptions = this.mapToLabelValuePair(targetOptions);

                //     if (this.compoundBillAddr?.state) {
                //         this.billingStateCode =
                //             this.billingStateOptions.find(opt => opt.label === this.compoundBillAddr.state)?.value || '';
                //     }
                // } else if (type === 'shipping') {
                    countryCode = this.shippingCountryCode;
                    countryLabel = this.getCountryLabel(countryCode, this.shippingCountryOptions);
                    targetOptions = countryLabel ? result[countryLabel] : [];
                    this.shippingStateOptions = this.mapToLabelValuePair(targetOptions);

                    // if (this.selectedShipAddress?.state) {
                        // this.shippingStateCode =
                        //     this.shippingStateOptions.find(opt => opt.label === this.selectedShipAddress.state)?.value || '';
                    // }
                // }
            })
            .catch(error => {
                console.error('Error fetching dependant picklists==>' + error);
            });
    }
    getCountryLabel(code, options) {
        const match = options.find(opt => opt.value === code);
        return match ? match.label : null;
    }
    handleSearchChange(event) {
        debugger;
        const name = event.target.name;
        if(name == 'opportunity'){
            this.searchOppKey = event.target.value.toLowerCase();
            if (this.searchOppKey == null || this.searchOppKey == '') {
                this.paginatedOppRecs = this.mainPaginatedOpps;
            } else {
                this.paginatedOppRecs = this.mainPaginatedOpps.filter(opp => opp.Name.includes(this.searchOppKey));
            }
        }else if(name == 'project'){
            this.searchProjKey = event.target.value.toLowerCase();
            if (this.searchProjKey == null || this.searchProjKey == '') {
                this.hasOtherProjects = true;
                this.finalPaginatedProjects = this.otherProjects;
                setTimeout(() => {
                    const modalPagination = this.template.querySelector('c-custom-pagination-comp[data-id="modal-pagination"]');
                    if (modalPagination) modalPagination.setPagination(5);
                }, 0); 
                // setTimeout(() => {
                //     const pagination = this.template.querySelector('c-custom-pagination-comp');
                //     if (pagination) pagination.setPagination(5);
                // });
            } else {
                const searchedList = this.otherProjects.filter(proj => proj.Name.toLowerCase().includes(this.searchProjKey));
                if(searchedList.length > 0){
                    this.hasOtherProjects = true;
                    this.finalPaginatedProjects = searchedList;
                    setTimeout(() => {
                        const modalPagination = this.template.querySelector('c-custom-pagination-comp[data-id="modal-pagination"]');
                        if (modalPagination) modalPagination.setPagination(5);
                    }, 0); 
                    // setTimeout(() => {
                    //     const pagination = this.template.querySelector('c-custom-pagination-comp');
                    //     if (pagination) pagination.setPagination(5);
                    // });
                }else{
                    this.paginatedOtherProjects = [];
                    this.finalPaginatedProjects = searchedList;
                    this.hasOtherProjects = false;
                }
            }
        }
    }
    connectedCallback() {
        debugger;
        console.log('Record ID:', this.recordId);
        const urlParams = new URLSearchParams(window.location.search);
        this.visitId = urlParams.get('visitId');
        console.log('Visit ID:', this.visitId);
        this.fetchlead();
        this.getAllPicklistValues();
        this.getAllPicklistValues1();
        this.getCountryDependentStates();
    }
    async getCountryDependentStates(){
        debugger;
        try{
            const result = await getFieldCountryDependencies({ objectName:'Opportunity', controllingField: 'Shipping_Address__CountryCode__s', dependentField: 'Shipping_Address__StateCode__s' })
            if(result){
                this.stateMaps = result;
            }
        }catch(error){
            console.error('Error while fetching the coutry state code');
        }
    }
    addOpportunity() {
        debugger;
        this.isShowModal = false;
        this.selectedProjectId = '';
        this.useSelectedAcc();
        const contact = this.leadDetails.Contact__c != null ? this.leadDetails.Contact__r : null;
        const lead = this.leadDetails != null ? this.leadDetails : null;
        this.oppRec = {
            ...this.oppRec,
            Name: contact
                ? `${contact.FirstName || ''} ${contact.LastName || ''}`.trim()
                : `${lead?.FirstName || ''} ${lead?.LastName || ''}`.trim(),
            LeadSource: this.leadDetails?.Source__c != null ? this.leadDetails.Source__c : null
        };
    }
    handleChangeOpp(event) {
        const { name, id, value } = event.target;
        this.oppRec[name] = value;
        if (this.oppRec.Name != null) {
            this.disableOppModal = false;
        }
        event.target.setCustomValidity('');
        event.target.reportValidity();
    }
    handleChangeProject(event){
        const { name, id, value } = event.target;
        this.projectRec[name] = value;
        if(name == 'Project_Category__c'){
            this.fetchDependantPickList(value);
        }else if(name == 'Project_Purpose__c'){
            this.fetchDependantPickList1(value);
        }
        else if(name == 'Project_Stage__c'){
            this.fetchDependantPickList2(value);
        }
        event.target.setCustomValidity('');
        event.target.reportValidity();
        console.log('Project Rec:', JSON.stringify(this.projectRec));
    }
    fetchDependantPickList(selectedControllingValue){
        debugger;
        getFieldDependencies({ objectName: 'Project__c', controllingField: 'Project_Category__c', dependentField: 'Project_Sub_Category__c' })
            .then(result => {
                this.projectSubCategoryOptions = selectedControllingValue ? result[selectedControllingValue] : [];
                this.projectSubCategoryOptions = this.mapToLabelValuePair(this.projectSubCategoryOptions);
            })
            .catch(error => {
                console.error('Error fetching dependant picklists==>' + error);
            });
    }
    fetchDependantPickList1(selectedControllingValue){
        debugger;
        getFieldDependencies({ objectName: 'Project__c', controllingField: 'Project_Purpose__c', dependentField: 'Project_Stage__c' })
            .then(result => {
                this.projectStageOptions = selectedControllingValue ? result[selectedControllingValue] : [];
                this.projectStageOptions = this.mapToLabelValuePair(this.projectStageOptions);
                this.projectSubStatusOptions = [];
            })
            .catch(error => {
                console.error('Error fetching dependant picklists==>' + error);
            });
    }
    fetchDependantPickList2(selectedControllingValue){
        debugger;
        getFieldDependencies({ objectName: 'Project__c', controllingField: 'Project_Stage__c', dependentField: 'Project_Sub_Status__c' })
            .then(result => {
                this.projectSubStatusOptions = selectedControllingValue ? result[selectedControllingValue] : [];
                this.projectSubStatusOptions = this.mapToLabelValuePair(this.projectSubStatusOptions);
            })
            .catch(error => {
                console.error('Error fetching dependant picklists==>' + error);
            });
    }

    createNewOrg() {
        debugger;
        this.showCreateNewOrg = true;
        const contact = this.leadDetails.Contact__c != null ? this.leadDetails.Contact__r : null;
        const lead = this.leadDetails != null ? this.leadDetails : null;
        const accRecType = this.leadDetails?.Customer_type__c != null ? this.accRecordTypeOptions.find(acc => acc.label == this.leadDetails.Customer_type__c) : null;
        this.accRec = {
            ...this.accRec,
            Name: contact?.Account?.Name || lead?.Company || '',
            FirstName: contact?.FirstName || lead?.FirstName || '',
            LastName: contact?.LastName || lead?.LastName || '',
            Email: contact?.Email || this.leadDetails?.Email || '',
            Phone: contact?.Phone || this.leadDetails?.Phone || '',
            RecordTypeId: accRecType ? accRecType.value : '',
            Proposed_division_code__c: this.leadDetails?.Proposed_division_code__c || '',
            Business_Unit__c: this.leadDetails?.Business_Unit__c || '',
            BillingStateCode: this.leadDetails?.StateCode || ''
        };
        // const accCategory = this.accRec.RecordTypeId != null ? this.accRecordTypeOptions.find(acc => acc.value == this.accRec.RecordTypeId) : null;
        // this.accRec.Account_Category__c = accCategory ? accCategory.label : '';
        console.log('Account Rec:', JSON.stringify(this.accRec));
    }
    createNewProject(){
        debugger;
        this.showCreateNewProject = true;
    }
    showAccSelectorPopUp() {
        this.showCreateNewOrg = false;
    }

    @track accId = '';
    showProjectSelectorPopUp() {
        debugger;
        this.selectedAccountId = '';
        if (this.selectedAccountId == null || this.selectedAccountId == '') {
            const isValid = this.validateRequiredFieldsByDataName('account-form');
            if (!isValid) {
                return;
            }
        }
        this.disableCreateNewOrgBtn = true;
        this.createAccAndConRecord();
        // createNewAccount({ accRec: this.accRec, leadId: this.recordId})
        // .then(result => {
        //     if (result) {
        //         this.accId = result ? result : '';
        //         this.showToast('Success', 'Account Created Successfully. Kindly Submit for Approval!!!', 'success');
        //         console.log('New Account Id:', this.accId);
        //         window.top.location.href = `/lightning/r/Account/${this.accId}/view`;
        //     }
        //     console.log('Account Id:', this.accId);
        // })
        // .catch(error => {
        //     console.error('Error creating account:', error);
        // });

        // this.fetchProjectDetails();
        // this.showCreateNewOrg = false;
        // this.showAccPopup = false;
        // this.showProjectPopup = true;
        // this.showAccSelectorPopUp();
        // this.showCreateNewProject = true;
    }
    hideProjectSelectorPopUp(){
        this.showCreateNewProject = false;
    }
    goBackToProjectCreation(){
        if(this.selectedAccountId == null || this.selectedAccountId == ''){
            this.showCreateNewOrg = true;
            this.showProjectPopup = false;
            this.showAccPopup = true;
        }else{
            this.showCreateNewProject = false;
        }
    }
    handleChangeAcc(event) {
        const { name, id, value } = event.target;
        this.accRec[name] = value;
        event.target.setCustomValidity('');
        event.target.reportValidity();
        const accCategory = this.accRec.RecordTypeId != null ? this.accRecordTypeOptions.find(acc => acc.value == this.accRec.RecordTypeId) : null;
        // this.accRec.Account_Category__c = accCategory ? accCategory.label : '';
        console.log('Account Rec:', JSON.stringify(this.accRec));
    }

    @track newOppId = '';
    createAccAndConRecord() {
        debugger;
        const createOpp = this.selectedAccountId != null && this.selectedAccountId != '' ? true : false;

        if ((this.selectedProjectId == null || this.selectedProjectId == '') && createOpp == true) {
            const isValid = this.validateRequiredFieldsByDataName('project-form');
            if (!isValid) {
                return;
            }
        }

        createAccountRecord({ accRec: this.accRec, oppRec: this.oppRec, projectRec: this.projectRec, leadId: this.recordId, selectedAccountId: this.selectedAccountId, selectedProjectId: this.selectedProjectId, createOpp: createOpp, visitId: this.visitId })
            .then(result => {
                if (result) {
                    this.newOppId = result?.oppId ? result.oppId : '';
                    if(this.visitId){
                        if(this.newOppId) {
                            this.showToast('Success', 'Opportunity Created Successfully!!!', 'success');
                            // window.top.location.href = '/lightning/n/Field_Visit?c__key=todaysTask';
                            window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                                detail: { recordId: this.newOppId },
                                bubbles: true,
                                composed: true
                            }));
                        } else if((this.newOppId == null || this.newOppId == '') && result.selectedAccId) {
                            this.showToast('Success', 'Account Created Successfully!!!', 'success');
                            // window.top.location.href = '/lightning/n/Field_Visit?c__key=todaysTask';
                            window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                                detail: { recordId: result.selectedAccId },
                                bubbles: true,
                                composed: true
                            }));
                        }
                    } else if(this.newOppId != null && this.newOppId != ''){
                        this.showToast('Success', 'Opportunity Created Successfully!!!', 'success');
                        // window.top.location.href = `/lightning/r/Opportunity/${this.newOppId}/view`;
                        window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                            detail: { recordId: this.newOppId },
                            bubbles: true,
                            composed: true
                        }));

                    }else if(result.selectedAccId != null && result.selectedAccId != '' && createOpp == false){
                        this.showToast('Success', 'Account Created Successfully. Kindly Submit for Approval!!!', 'success');
                        // window.top.location.href = `/lightning/r/Account/${result.selectedAccId}/view`;
                        window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                            detail: { recordId: result.selectedAccId },
                            bubbles: true,
                            composed: true
                        }));
                    }else{
                        this.oppDetails = result?.oppList?.length > 0 ? result.oppList : [];
                        console.log('Opportunity Details:', JSON.stringify(this.oppDetails));
                        this.selectedAccountId = this.selectedAccountId != null && this.selectedAccountId != '' ? this.selectedAccountId : result?.selectedAccId;
                        console.log('Selected Account Id:', this.selectedAccountId);
                        setTimeout(() => {
                            const pagination = this.template.querySelector('c-custom-pagination-comp');
                            if (pagination) pagination.setPagination(5);
                        });
                        this.showAccPopup = false;
                        this.showProjectPopup = false;
                        this.oppRec = {};
                        this.projectRec = {};
                        this.accRec = {};
                        this.accountSelected = false;
                        this.selectedProjectId = '';
                        this.disableUseSelectedAcc = true;
                        this.disableUseSelectedProj = true;
                        this.fetchlead();
                        this.showToast('Success', 'Opportunity Created Successfully', 'success');
                    }
                }
            })
            .catch(error => {
                console.error('Error creating account and opportunity:', error);
            });
    }

    validateRequiredFieldsByDataName(dataName) {
        const fields = this.template.querySelectorAll(`[data-name="${dataName}"]`);
        let allValid = true;
        let missingFields = [];

        fields.forEach((field) => {
            const value = field.value ? field.value.trim() : '';
            const isRequired = field.required;

            if (isRequired && !value) {
                allValid = false;
                const label = field.label || field.placeholder || field.name || 'Unnamed field';
                missingFields.push(label);
                field.setCustomValidity('This field is required.');
                field.reportValidity();
            } else {
                field.setCustomValidity('');
            }
        });

        if (!allValid) {
            this.showToast('Error', 'Please fill out the following:\n' + missingFields.join(', '), 'error');
        }
        return allValid;
    }

    saveOppRec() {
        debugger;
        const isValid = this.validateRequiredFieldsByDataName('opp-form');
        if (!isValid) {
            return;
        }
        if (this.oppRec.Name == '' || this.oppRec.Name == null) {
            this.showToast('Error', 'Please Enter Opportunity Name', 'error');
            return;
        }
        this.isShowModal = false;
        if(this.selectedShipAddress) {
            this.oppRec.Shipping_Address__Street__s = this.selectedShipAddress.street || '';
            this.oppRec.Shipping_Address__City__s = this.selectedShipAddress.city || '';
            this.oppRec.Shipping_Address__StateCode__s = this.stateMap[this.selectedShipAddress.state] || '';
            this.oppRec.Shipping_Address__Country__s = this.countryMap[this.selectedShipAddress.country] || '';
            this.oppRec.Shipping_Address__PostalCode__s = this.selectedShipAddress.postalCode || '';
        }
        if(this.isProjectAddr){
            const address = this.otherProjects.find(proj => proj.Id == this.addrId);
            if(address){
                this.oppRec.Shipping_Address__Street__s = address.Project_Location__Street__s || '';
                this.oppRec.Shipping_Address__City__s = address.Project_Location__City__s || '';
                this.oppRec.Shipping_Address__StateCode__s = address.Project_Location__StateCode__s || '';
                this.oppRec.Shipping_Address__Country__s = address.Project_Location__CountryCode__s || '';
                this.oppRec.Shipping_Address__PostalCode__s = address.Project_Location__PostalCode__s || '';
            }
        }
        if(this.selectedProjectId == '' ){
            this.oppRec.Shipping_Address__Street__s = this.projectRec.Project_Location__Street__s || '';
            this.oppRec.Shipping_Address__City__s = this.projectRec.Project_Location__City__s || '';
            this.oppRec.Shipping_Address__StateCode__s = this.projectRec.Project_Location__StateCode__s || '';
            this.oppRec.Shipping_Address__Country__s = this.projectRec.Project_Location__CountryCode__s || '';
            this.oppRec.Shipping_Address__PostalCode__s = this.projectRec.Project_Location__PostalCode__s || '';
        }

        this.createAccAndConRecord();
    }

    showCloseReminderPopup() {
        this.isShowReminderPopup = true;
    }
    hideCloseReminderPopup() {
        this.isShowReminderPopup = false;
    }
    handleCancel() {
        this.isShowReminderPopup = false;
        if(this.visitId){
            // window.top.location.href = '/lightning/n/Field_Visit?c__key=todaysTask';
            window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                detail: { recordId: '/lightning/n/Field_Visit?c__key=todaysTask' },
                bubbles: true,
                composed: true
            }));
        }else if (this.recordId != null && this.recordId != '') {
            const recordId = this.recordId;
            // window.top.location.href = `/lightning/r/Lead/${recordId}/view`;
            window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                detail: { recordId: recordId },
                bubbles: true,
                composed: true
            }));
        } else {
            // window.top.location.href = '/lightning/o/Lead/list';
            window.dispatchEvent(new CustomEvent("navigateFromLwc", {
                detail: { url: '/one/one.app#/sObject/Lead/list' },
                bubbles: true,
                composed: true
            }));
        }
    }

    @track paginatedOtherProjects = [];
    @track mainPaginatedOtherProjects = [];

    jobPaginationCallback1(event){
        debugger;
        console.log('Project Pagination');
        this.paginatedOtherProjects = event.detail.recordToDisplay;
        this.mainPaginatedOtherProjects = this.paginatedOtherProjects;
        this.hasOtherProjects = this.paginatedOtherProjects.length > 0 ? true : false;
        if (this.selectedProjectId != null && this.selectedProjectId != '') {
            this.paginatedOtherProjects = this.paginatedOtherProjects.map(proj => ({...proj, isChecked: proj.Id === this.selectedProjectId }));
            this.disableUseSelectedProj = false;
        }
    }

    @track hasOppRecords = false;
    jobPaginationCallback(event) {
        debugger;
        this.paginatedOppRecs = event.detail.recordToDisplay;
        this.mainPaginatedOpps = this.paginatedOppRecs;
        this.hasOppRecords = this.paginatedOppRecs.length > 0 ? true : false;
    }

    closeAccModal() {
        this.showAccPopup = false;
        this.oppRec = {};
    }
    closeProjectModal() {
        this.showProjectPopup = false;
        this.projectRec = {};
    }

    @track selectedProjectId = '';
    handleAccountSelection(event) {
        debugger;
        const dataName = event.target.dataset.name;
        if(dataName == 'account') {
            this.selectedAccountId = event.target.value;
            console.log('Selected Account Id:', this.selectedAccountId);
            this.disableUseSelectedAcc = this.selectedAccountId != null && this.selectedAccountId != '' ? false : true;
        }
        if(dataName == 'project') {
            this.selectedProjectId = event.target.value;
            this.disableUseSelectedProj = this.selectedProjectId != null && this.selectedProjectId != '' ? false : true;
            console.log('Selected Project Id:', this.selectedProjectId);
            this.finalPaginatedProjects = this.finalPaginatedProjects.map(proj => ({...proj, isChecked: proj.Id === this.selectedProjectId }));
            this.paginatedOtherProjects = this.paginatedOtherProjects.map(proj => ({...proj, isChecked: proj.Id === this.selectedProjectId }));           
        }
        if(dataName == 'normalProjectSelection' ){
            this.selectedProjectId = event.target.value;
            this.disableUseSelectedProj = this.selectedProjectId != null && this.selectedProjectId != '' ? false : true;
        }
    }

    @track gstNumber = '';
    useSelectedAcc() {
        debugger;
        checkForAccApproval({ accId : this.selectedAccountId })
        .then(result => {
            if(result){
                this.gstNumber = result.GST_Number__c != null ? result.GST_Number__c : '';
                this.projectRec.GST_Number__c = this.gstNumber;
                if(result.Finance_Approval_Status__c === 'Approved' || result.RecordType.Name == 'End User'){
                    if(result.BillingAddress){
                        this.billAddress = result.BillingAddress;
                        this.oppRec.Billing_Address__Street__s = this.billAddress.street || '';
                        this.oppRec.Billing_Address__City__s = this.billAddress.city || '';
                        this.oppRec.Billing_Address__StateCode__s = this.stateMap[this.billAddress.state] || '';
                        this.oppRec.Billing_Address__PstalCode__s = this.billAddress.postalCode || '';
                        this.oppRec.Billing_Address__CountryCode__s = this.countryMap[this.billAddress.country] || '';
                        this.formattedBillAddress = this.billAddress
                            ?[
                                    this.billAddress.street,
                                    this.billAddress.city,
                                    this.billAddress.state,
                                    this.billAddress.postalCode,
                                    this.billAddress.country
                            ]
                            .filter(part => part)
                            .join(', ')
                            : '';
                        console.log('formattedBillAddress ---> ' + this.formattedBillAddress);
                    } else {
                        this.noBillAddr = true;
                    }
                    if(result.ShippingAddress || result.Address__c) {
                        if(result.ShippingAddress) this.shipAddress.push({'Id': 0, 'address': result.ShippingAddress,source:'Account'});
                        if (Array.isArray(result.Addresses__r)) {
                            var index = 1;
                            result.Addresses__r.forEach(addr => {
                                if (addr?.Shipping_Address__c) {
                                    this.shipAddress.push({'Id': index, 'address': addr.Shipping_Address__c,source:'Account'});
                                    ++index;
                                }
                            });
                        }
                        this.formattedShipAddresses = this.shipAddress.map((addr, index) => {
                            let formattedShipAddr = addr.address
                                ? [
                                    addr.address.street,
                                    addr.address.city,
                                    addr.address.state,
                                    addr.address.postalCode,
                                    addr.address.country
                                ]
                                .filter(part => part)
                                .join(', ')
                                : '';
                            console.log('formattedShipAddr ---> ' + formattedShipAddr);
                            return {
                                Id : index,
                                address : formattedShipAddr,
                                selected : false,
                                source : addr.source
                            }
                        });
                    } else {
                        this.noShipAddr = true;
                    }
                    this.disableUseSelectedAcc = true;
                    this.showAccPopup = false;
                    this.showProjectPopup = true;
                    this.showCreateNewProject = false;
                    this.queryAllProjects();
                    // this.fetchProjectDetails();
                }else if(result.Finance_Approval_Status__c === 'Sent'){
                    this.showToast('Error', 'Selected Account is not approved yet. Please select another account or create a new one.', 'error');
                }else if(!result.Finance_Approval_Status__c){
                    this.showToast('Error', 'Selected Account is not Submitted for Approval/Under Approval.', 'error');
                }
            }
        })
        .catch(error => {
            console.error('Error checking account approval: ', error);
            this.showToast('Error', 'An error occurred while checking account approval.', 'error');
        });
    }

    handleSelect(event) {
        const selectedId = event.target.dataset.id;
        this.formattedShipAddresses = this.formattedShipAddresses.map(addr => ({
            ...addr,
            selected: addr.Id === selectedId
        }));
        this.isProjectAddr = this.formattedShipAddresses.find(addr => addr.Id === selectedId)?.source == 'Project';
        this.addrId = selectedId;
        const selected = this.shipAddress.find(addr => addr.Id == selectedId);
        if (selected) {
            this.selectedShipAddress = selected.address;
            console.log('Selected Shipping Address:', this.selectedShipAddress);
        }
    }

    useSelectedProject(){
        debugger;
        this.disableUseSelectedProj = true;
        this.isShowModal = true;
        this.showProjectPopup = false;

        const selectedProject = this.finalPaginatedProjects.find(proj => proj.Id === this.selectedProjectId);
        if(selectedProject){
            let formattedShipAddr = selectedProject
                            ? [
                                selectedProject.Project_Location__Street__s,
                                selectedProject.Project_Location__City__s,
                                selectedProject.Project_Location__StateCode__s,
                                selectedProject.Project_Location__PostalCode__s,
                                selectedProject.Project_Location__CountryCode__s
                            ]
                            .filter(part => part)
                            .join(', ')
                            : '';
            this.formattedShipAddresses = [...this.formattedShipAddresses,{
                Id: selectedProject.Id,
                address: formattedShipAddr,
                source: 'Project'
            }]
        }
        
    }

    @track searchedProject = '';
    @track otherProjects = [];
    @track hasOtherProjects = false;
    queryAllProjects(){
        debugger;
        this.disableUseSelectedProj = true;
        // this.showProjectPopup = false;

        getAllProjects({searchedProject: this.searchedProject, leadId: this.recordId})
        .then(result => {
            if (result) {
                this.otherProjects = result && result.length > 0 ? result : [];
                this.otherProjects = this.otherProjects.map(proj => ({...proj, isChecked : false}))
                this.finalPaginatedProjects = this.otherProjects;
                this.hasOtherProjects = this.otherProjects.length == 0 ? false : true;

                let preferredProjectId = this.selectedProjectId || this.defaultProjectIdFromLead;

                if (preferredProjectId) {
                    const idx = this.otherProjects.findIndex(p => p.Id === preferredProjectId);
                    if (idx !== -1) {
                        const [preferred] = this.otherProjects.splice(idx, 1);
                        this.otherProjects.unshift(preferred);
                        this.selectedProjectId = preferredProjectId;
                    }
                }


                if(this.otherProjects.length > 0){
                    setTimeout(() => {
                        const modalPagination = this.template.querySelector('c-custom-pagination-comp[data-id="modal-pagination"]');
                        if (modalPagination) modalPagination.setPagination(5);
                    }, 0); 
                    // setTimeout(() => {
                    //     const pagination = this.template.querySelector('c-custom-pagination-comp');
                    //     if (pagination) pagination.setPagination(5);
                    // });
                }
            }
        })
        .catch(error => {
            console.error('Error fetching all projects: ', error);
        });
    }

    @track projectDetails = [];
    @track noProjectDetails = false;
    

    @track contactExists = false;
    @track classificationNotMQL = false;
    @track hasProposedDivisionCode = false;
    @track showErrorMessage = false;

    @track isChannelPartnerFieldsMissing = false;

    @track defaultProjectIdFromLead = '';

    fetchlead() {
        debugger;
        getleadDetails({ leadId: this.recordId })
            .then(result => {
                if (result) {
                    this.leadDetails = result.leadList && result.leadList[0] != null ? result.leadList[0] : {};
                    this.stateMap = result.stateMap;
                    this.countryMap = result.countryMap;
                    this.hasProposedDivisionCode = this.leadDetails?.Proposed_division_code__c != null ? true : false;
                    this.classificationNotMQL = this.leadDetails?.RecordType.Name != 'SQL' ? true : false;
                    this.defaultProjectIdFromLead = this.leadDetails.Project__c || '';

                    const lead1 = this.leadDetails;
                    if (lead1.Customer_type__c === 'Channel partner' && (!lead1.Nature_of_Business__c || !lead1.Principal_Suppliers__c)) {
                        this.isChannelPartnerFieldsMissing = true;
                    } else {
                        this.isChannelPartnerFieldsMissing = false;
                    }
                    this.showErrorMessage = this.classificationNotMQL || !this.hasProposedDivisionCode || this.isChannelPartnerFieldsMissing ? true : false;
                    // this.showErrorMessage = this.classificationNotMQL || !this.hasProposedDivisionCode ? true : false;
                    // this.contactExists = result.leadList[0]?.Contact__c != null ? true : false;
                    this.oppDetails = result.oppList && result.oppList.length > 0 ? result.oppList : [];
                    this.hasOppRecords = this.oppDetails.length > 0 ? true : false;
                    if(this.oppDetails.length > 0){
                        setTimeout(() => {
                            const pagination = this.template.querySelector('c-custom-pagination-comp');
                            if (pagination) pagination.setPagination(5);
                        });
                    }
                    this.accDetails = result.accList && result.accList.length > 0 ? result.accList : [];
                    this.accRecordTypeOptions = result.accRecTypeList && result.accRecTypeList.length > 0 ? result.accRecTypeList.map(acc => ({ label: acc.Name, value: acc.Id })) : [];
                    this.showNoAccRecMsg = this.accDetails.length == 0 ? true : false;
                    const contact = this.leadDetails.Contact__c != null ? this.leadDetails.Contact__r : null;
                    const lead = this.leadDetails != null ? this.leadDetails : null;
                    this.hasLead = lead != null ? true : false;
                    this.oppRec = {
                        ...this.oppRec,
                        Name: contact ? `${contact.FirstName || ''} ${contact.LastName || ''}`.trim() : `${lead?.FirstName || ''} ${lead?.LastName || ''}`.trim(),
                        LeadSource: this.leadDetails?.Source__c != null ? this.leadDetails.Source__c : null
                    };
                }
                console.log('lead Details:', JSON.stringify(this.leadDetails));
            })
            .catch(error => {
                console.error('Error fetching lead: ', error);
            });
    }

    navigateToRecordView(event) {
        const redirectId = event.currentTarget.dataset.id;
        window.dispatchEvent(new CustomEvent("navigateFromLwc", {
            detail: { recordId: redirectId },
            bubbles: true,
            composed: true
        }));
    }

    showModalBox() {
        debugger;
        const createOpp = this.selectedAccountId != null && this.selectedAccountId != '' ? true : false;
         if ((this.showCreateNewProject  || this.showProjectPopup == '') && createOpp == true) {
            const isValid = this.validateRequiredFieldsByDataName('project-form');
            if (!isValid) {
                return;
            }
        }
        if(this.projectRec.Project_Location__City__s == null || this.projectRec.Project_Location__City__s == '' || this.projectRec.Project_Location__Street__s == null || this.projectRec.Project_Location__Street__s == '' || this.projectRec.Project_Location__PostalCode__s == null || this.projectRec.Project_Location__PostalCode__s == '' || this.projectRec.Project_Location__CountryCode__s == null || this.projectRec.Project_Location__CountryCode__s == '' || this.projectRec.Project_Location__StateCode__s == null || this.projectRec.Project_Location__StateCode__s == ''){
            this.showToast('Error', 'Please enter Complete address', 'error');
            return;
        }
        // if(this.Project_Location__Street__s == null || this.Project_Location__Street__s == ''){
        //     this.showToast('Error', 'Please enter Street', 'error');
        //     return;
        // }
        // if(this.projectRec.Project_Location__PostalCode__s == null || this.projectRec.Project_Location__PostalCode__s == ''){
        //     this.showToast('Error', 'Please enter Postal Code', 'error');
        //     return;
        // }
        // if(this.projectRec.Project_Location__CountryCode__s == null || this.projectRec.Project_Location__CountryCode__s == ''){
        //     this.showToast('Error', 'Please enter Country', 'error');
        //     return;
        // }
        // if(this.projectRec.Project_Location__StateCode__s == null || this.projectRec.Project_Location__StateCode__s == ''){
        //     this.showToast('Error', 'Please enter State', 'error');
        //     return;
        // }

        this.selectedProjectId = '';
        this.disableUseSelectedProj = true;
        this.showProjectPopup = false;
        this.showCreateNewProject = false;
        this.isShowModal = true;
        this.projectRec.Project_Location__StateCode__s = this.shippingStateCode;
        this.formattedShipAddresses = [...this.formattedShipAddresses,{
            address:this.projectRec.Project_Location__City__s+', '+this.projectRec.Project_Location__Street__s+', '+this.projectRec.Project_Location__PostalCode__s+', '+this.projectRec.Project_Location__StateCode__s+', '+this.projectRec.Project_Location__CountryCode__s,
            source:'Project',
            selected: true
        }]
        
        
    }

    hideModalBox() {
        this.isShowModal = false;
    }

    @track leadSourceOptions = [];
    @track accRecordTypeOptions = [];
    @track typeOptions = [];
    // @track accCategoryOptions = [];
    @track projectTypeOptions = [];
    @track projectCategoryOptions = [];
    @track projectStageOptions = [];
    @track projectSubStatusOptions = [];
    @track projectPurposeOptions = [];
    @track projectSubCategoryOptions = [];

    objByField = {
        Type: 'Opportunity',
        LeadSource: 'Opportunity',
        // Account_Category__c: 'Account',
        Project_Types__c: 'Project__c',
        Project_Category__c: 'Project__c',
        Project_Stage__c: 'Project__c',
        Project_Sub_Status__c: 'Project__c',
        Project_Purpose__c: 'Project__c',
    };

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

    processPicklistValues(result) {
        debugger;
        if (result) {
            this.typeOptions = this.mapToLabelValuePair(result['Type']);
            this.leadSourceOptions = this.mapToLabelValuePair(result['LeadSource']);
            // this.accCategoryOptions = this.mapToLabelValuePair(result['Account_Category__c']);
            this.projectTypeOptions = this.mapToLabelValuePair(result['Project_Types__c']);
            this.projectCategoryOptions = this.mapToLabelValuePair(result['Project_Category__c']);
            // this.projectStageOptions = this.mapToLabelValuePair(result['Project_Stage__c']);
            // this.projectSubStatusOptions = this.mapToLabelValuePair(result['Project_Sub_Status__c']);
            this.projectPurposeOptions = this.mapToLabelValuePair(result['Project_Purpose__c']);
        }
    }

    mapToLabelValuePair(values) {
        debugger;
        return values.map(value => ({
            label: value, value: value
        }));
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
    handleChangeProjectAddress(event){
        debugger;
        const address = event.detail;
        this.projectRec = {
            ...this.projectRec,
            Project_Location__Street__s: address.street,
            Project_Location__City__s: address.city,
            Project_Location__StateCode__s: address.province,
            Project_Location__CountryCode__s: address.country,
            Project_Location__PostalCode__s: address.postalCode
        };
        this.shippingCountryCode = this.projectRec.Project_Location__CountryCode__s!=null  && this.projectRec.Project_Location__CountryCode__s!=undefined && this.projectRec.Project_Location__CountryCode__s!='' ? this.projectRec.Project_Location__CountryCode__s : 'IN';
        this.shippingStateCode = this.projectRec.Project_Location__StateCode__s!=null  && this.projectRec.Project_Location__StateCode__s!=undefined && this.projectRec.Project_Location__StateCode__s!='' ? this.stateMaps[this.shippingCountryCode][this.projectRec.Project_Location__StateCode__s] : 'KA';
        this.getDependantPicklists('Shipping_Address__CountryCode__s', 'Shipping_Address__StateCode__s', 'shipping');
    }
    get hasprojectStageOptions(){
        return this.projectStageOptions && this.projectStageOptions.length > 0;
    }
    get hasprojectSubStatusOptions(){
        return this.projectSubStatusOptions && this.projectSubStatusOptions.length > 0;
    }
}