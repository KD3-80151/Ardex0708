import { LightningElement, track, wire, api } from 'lwc';
import getRoleName from '@salesforce/apex/salesServiceVisitController.getRoleName';
import getUsersList from '@salesforce/apex/salesServiceVisitController.getUsersList';
import createVisit from '@salesforce/apex/salesServiceVisitController.createVisit';
import getOwnerIdBasedOnTerritory from '@salesforce/apex/salesServiceVisitController.getOwnerIdBasedOnTerritory';
import validateNoOfVisit from '@salesforce/apex/salesServiceVisitController.validateNoOfVisit';
import getAdresses from '@salesforce/apex/salesServiceVisitController.getAdresses';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAllPickListVal from '@salesforce/apex/convertJourneyController.getAllPickListVal';
import { CurrentPageReference } from 'lightning/navigation';
import Id from '@salesforce/schema/Account.Id';

export default class SalesServiceVisitComp extends LightningElement {
    @track hasAccessToCreateVisit = true;
    @track roleName = '';
    @track selectObject = true;
    @track selectedObject = '';
    @track showVisitScreen = false;
    @track visitRecord = {};
    @track currentUserId = '';
    @track isSelfUser = true;
    @track accUsersList = [];
    @track visitTypeOptions = [];
    @track addresses = [];
    @track billAddresses=[];
    @track formattedAddresses = [];
    @track formattedBillAddresses=[];
    @track stateMap;
    @track countryMap;
    @track selectedAddress;
    @track selectedBillAddress;
    @track addressScreen = false;
    @track noAddr = false;
    @track noBillAddr=false;
    @track disableTypeOfUser = true;
    @track minDateTime;
    @track moveToPreviousPage = false;
    @track tabName = '';
    @track isLoading = false;

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        debugger;
        if (currentPageReference) {
            this.tabName = currentPageReference.state.c__key || '';
            this.moveToPreviousPage = this.tabName ? true : false;
        }
    }
    accUserOptions = [
        { label: 'Self', value: 'Self' },
        { label: 'Assign A User', value: 'Other User' }
    ];
    objectOptions = [
        { label: 'Existing Customer', value: 'Account' },
        // { label: 'Opportunity', value: 'Opportunity' },
        // { label: 'Sample', value: 'Sample__c' },
        { label: 'New Customer', value: 'Lead' },
        // { label: 'Project', value: 'Project__c' },
        // { label: 'Case', value: 'Case' },
    ];
    connectedCallback() {
        debugger;
        this.fetchRoleName();
     //   this.getAllPicklistValues();
        const now = new Date();
        const formatted = now.toISOString().slice(0,16);
        this.minDateTime = formatted;
    }
    // objByField = {
    //     Visit_Type__c: 'Visit__c',
    // };
    // getAllPicklistValues() {
    //     debugger;
    //     getAllPickListVal({ ObjectByField: this.objByField })
    //     .then(result => {
    //         this.processPicklistValues(result);
    //     })
    //     .catch(error => {
    //         console.error('Error==>' + error);
    //     });
    // }
    // processPicklistValues(result) {
    //     debugger;
    //     if (result) {
    //         this.visitTypeOptions = this.mapToLabelValuePair(result['Visit_Type__c']);
    //     }
    // }
    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }
    @track isAccount = false;
    @track isOpportunity = false;
    @track isSample = false;
    @track isLead = false;
    @track isProject = false;
    @track isCase = false;
    @track showOpportunities = false;
    handleObjectChange(event) {
        debugger;
        this.selectedObject = event.detail.value;
        this.isAccount = this.selectedObject === 'Account';
        this.isOpportunity = this.selectedObject === 'Opportunity';
        this.isSample = this.selectedObject === 'Sample__c';
        this.isLead = this.selectedObject === 'Lead';
        this.isProject = this.selectedObject === 'Project__c';
        this.isCase = this.selectedObject === 'Case';
    }
    goToVisitScreen(){
        debugger;
        if(this.selectedObject === ''){
            this.showToast('Error', 'Please select any object to create Visit!!!', 'error');
            return;
        }
        if(this.isAccount){
            this.visitTypeOptions = [
                { label: 'Sampling', value: 'Sampling' },
                { label: 'Opportunity Followup', value: 'Opportunity Followup' },
                { label: 'Periodic Visit', value: 'Periodic Visit' },
                { label: 'Branding Activity', value: 'Branding Activity' },
                { label: 'Marketing Activity', value: 'Marketing Activity' },
                { label: 'Case Complaint', value: 'Case Complaint' },
                { label: 'Payment Collection', value: '	Payment Collection' }
            ];
        }
        if(this.isLead){
            this.visitTypeOptions = [
                { label: '	Enquiry Followup', value: '	Enquiry Followup' },
                { label: 'Account Registeration', value: 'Account Registeration' }
            ];
        }
        
        this.showVisitScreen = true;
        this.selectObject = false;

    }
    handleFieldChange(event){
        debugger;
        const name = event.target.name;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        this.visitRecord[name] = value;
       if (name === 'Visit_Type__c') {
            this.showOpportunities = (value === 'Opportunity Followup');

            if (!this.showOpportunities) {
                this.visitRecord.Opportunity__c = null;
            }
        }
        console.log('this.visitRecord ===> ' + JSON.stringify(this.visitRecord));
    }

    get opportunityFilter() {
        if (this.visitRecord.Account__c) {
            return {
                criteria: [
                    {
                        fieldPath: 'AccountId',
                        operator: 'eq',
                        value: this.visitRecord.Account__c
                    }
                ]
            };
        }
        return {};
    }
    handleOpportunityChange(event) {
        this.visitRecord.Opportunity__c = event.detail.recordId;
    }
    goBackToObjectSelection(){
        debugger;
        this.showVisitScreen = false;
        this.selectObject = true;
        this.visitRecord = {};
        this.isSelfUser = true;
        this.accUsersList = [];
        this.showOpportunities = false;
    }
    selfOrOtherUser(event){
        debugger;
        const value = event.detail.value;
        const name = event.target.name;
        this.visitRecord[name] = value;
        if(value === 'Self'){
            this.isSelfUser = true;
            this.visitRecord.OwnerId = this.currentUserId;
            this.visitRecord.OwnerName = this.currentUserName;
            this.accUsersList = [];
        }else{
            this.isSelfUser = false;
            this.fetchListOfUsersBasedonTerritory();
        }
    }
    fetchListOfUsersBasedonTerritory(){
        getUsersList({accId : this.visitRecord.Account__c})
        .then(result => {
            const uniqueMap = new Map();
            const tempList = [];
            result.forEach(user => {
                const userId = user.UserId;
                const userName = user.User.Name;
                if(!uniqueMap.has(userId)){
                    uniqueMap.set(userId, {label: userName, value: userId});
                    tempList.push({ label: userName, value: userId });
                }
            });
            this.accUsersList = tempList;
            console.log('accUsersList ===> ' + JSON.stringify(this.accUsersList));
        })
        .catch(error => {
            console.error('Error fetching users list:', error);
        });
    }
    recordPickerChange(event){
        debugger;
        const name = event.target.name;
        const recordId = event.detail.recordId;
        if(recordId == null){
            this.visitRecord.Visit_Address__Street__s = '';
            this.visitRecord.Visit_Address__City__s = '';
            this.visitRecord.Visit_Address__State__s = '';
            this.visitRecord.Visit_Address__Country__s = '';
            this.visitRecord.Visit_Address__PostalCode__s = '';
            this.accUsersList = [];
        }
        getAdresses({objectName : name, recordId : recordId})
        .then(result => {
            if(result) {
                this.addresses = result.address ? result.address.map((addr, index) => ({
                    Id : index,
                    address : addr
                })) : [];
                this.formattedAddresses = result.address ? result.address.map((addr, index) => {
                    // let shipAddr = addr.address;
                    let formattedShipAddr = addr
                        ? [
                            addr.street,
                            addr.city,
                            addr.state,
                            addr.postalCode,
                            addr.country
                        ]
                        .filter(part => part)
                        .join(', ')
                        : '';
                    console.log('formattedShipAddr ---> ' + formattedShipAddr);
                    return {
                        Id : index,
                        address : formattedShipAddr,
                        selected : false
                    }
                }) : [];

                // Billing address
                this.billAddresses=result.addressBill ? result.addressBill.map((addr,index) => ({
                    Id:index,
                    address:addr
                })) : [];

                this.formattedBillAddresses=result.addressBill ? result.addressBill.map((addr,index) =>{
                    let formattedBillAddr=addr
                    ?[
                            addr.street,
                            addr.city,
                            addr.state,
                            addr.postalCode,
                            addr.country
                    ]
                    .filter(part => part)
                    .join(', ')
                    : '';
                    console.log('formattedBilladdr --->'+ formattedBillAddr);
                    return {
                        Id:index,
                        addressBill:formattedBillAddr,
                        selected:false
                    }
                }) : [];
                this.stateMap = result.stateMap;
                this.countryMap = result.countryMap;
                if(this.addresses.length > 0 || this.billAddresses.length>0){
                    this.noAddr = false;
                    this.addressScreen = this.addresses.length + this.billAddresses.length > 1 ? true : false;
                    if(this.addresses.length+this.billAddresses.length == 1){
                        if(this.billAddresses.length==1) {
                            this.visitRecord.Visit_Address__Street__s = this.billAddresses[0].address.street || '';
                            this.visitRecord.Visit_Address__City__s = this.billAddresses[0].address.city || '';
                            this.visitRecord.Visit_Address__State__s = this.stateMap[this.billAddresses[0].address.state] || '';
                            this.visitRecord.Visit_Address__Country__s = this.countryMap[this.billAddresses[0].address.country] || '';
                            this.visitRecord.Visit_Address__PostalCode__s = this.billAddresses[0].address.postalCode || '';
                        }
                        else{
                            this.visitRecord.Visit_Address__Street__s = this.addresses[0].address.street || '';
                            this.visitRecord.Visit_Address__City__s = this.addresses[0].address.city || '';
                            this.visitRecord.Visit_Address__State__s = this.stateMap[this.addresses[0].address.state] || '';
                            this.visitRecord.Visit_Address__Country__s = this.countryMap[this.addresses[0].address.country] || '';
                            this.visitRecord.Visit_Address__PostalCode__s = this.addresses[0].address.postalCode || '';
                        }
                    }
                }else{
                    this.noAddr = true;
                }
            }else {
                this.noAddr = true;
            }
            if(this.billAddresses.length > 0){
                this.noBillAddr=false;
            }
            else{
                this.noBillAddr=true;
            }
        })
        .catch(error => {
            console.error('Error fetching address:', error);
        })
        console.log(name, recordId);
        this.visitRecord[name] = recordId;
        this.disableTypeOfUser = false;
    }
    handleSelect(event) {
        const selectedId = event.target.dataset.id;
        this.formattedAddresses = this.formattedAddresses.map(addr => ({
            ...addr,
            selected: addr.Id == selectedId
            
        }));
        this.formattedBillAddresses = this.formattedBillAddresses.map(addr => ({
            ...addr,
            selected:false
            
        }));
        const selected = this.addresses.find(addr => addr.Id == selectedId);
        if (selected) {
            this.selectedAddress = selected;
            console.log('Selected Shipping Address:', this.selectedAddress);
        }
    }

    handleSelectBillAddress(event){
        const selectedBillId = event.target.dataset.id;
        this.formattedBillAddresses=this.formattedBillAddresses.map(addr => ({
            ...addr,
            selected: addr.Id == selectedBillId
        }));
        this.formattedAddresses = this.formattedAddresses.map(addr => ({
            ...addr,
            selected:false
            
        }));
        const selectedBill= this.billAddresses.find(addr => addr.Id == selectedBillId);
        if(selectedBill){
            this.selectedAddress = selectedBill;
            
            console.log('Selected Billing Address: ', this.selectedAddress);
        }
    }

    handleSubmit() {
        this.visitRecord.Visit_Address__Street__s = this.selectedAddress.address.street || '';
        this.visitRecord.Visit_Address__City__s = this.selectedAddress.address.city || '';
        this.visitRecord.Visit_Address__State__s = this.stateMap[this.selectedAddress.address.state] || '';
        this.visitRecord.Visit_Address__Country__s = this.countryMap[this.selectedAddress.address.country] || '';
        this.visitRecord.Visit_Address__PostalCode__s = this.selectedAddress.address.postalCode || '';
        this.hideModalBox();
    }
    hideModalBox() {  
        this.addressScreen = false;
    }
    @track isSalesUser = false;
    @track isServiceUser = false;
    @track currentUserName = '';
    fetchRoleName() {
        debugger;
        getRoleName()
        .then(result => {
            if (result) {
                this.currentUserId = result.Id;
                this.currentUserName = result.FirstName + ' ' + result.LastName;
                this.roleName = result.UserRole.Name;
                this.hasAccessToCreateVisit = this.roleName === 'Solution Consultant' || this.roleName === 'Service Consultant';
                this.isSalesUser = this.roleName === 'Solution Consultant';
                this.isServiceUser = this.roleName === 'Service Consultant';
                console.log('roleName ===> ' + this.roleName);

                if(this.isServiceUser){
                    this.objectOptions = [
                          //  { label: 'Sample', value: 'Sample__c' },
                            { label: 'Lead', value: 'Lead' },
                          //  { label: 'Case', value: 'Case' },
                        ];
                }
            }
        })
        .catch(error => {
            console.error('Error fetching profile name:', error);
        });
    }
    showTypeOfUser(){
        const showTypeOfUser = this.isAccount === false && this.isServiceUser;
        console.log('showTypeOfUser ===> ' + showTypeOfUser);
        return showTypeOfUser;
    }
    async createVisitRec() {
        debugger;
        this.isLoading = true;  // show spinner

        
        if (!this.visitRecord.Visit_Type__c || !this.visitRecord.Visit_Date_Time__c || !this.visitRecord.typeOfUser) {
            this.showToast('Error', 'Please fill all the required fields!!!', 'error');
            return;
        }

        if (this.showOpportunities && !this.visitRecord.Opportunity__c) {
            this.showToast('Error', 'Please select an Opportunity', 'error');
            return;
        }

        if(this.visitRecord.typeOfUser === 'Self'){
            this.visitRecord.Visit_Status__c='Accepted'
        }

        this.visitRecord = {
            ...this.visitRecord,
            Visit_Created_From__c:
                this.tabName === 'todaysTask' && this.visitRecord.typeOfUser === 'Self' ? 'FV - Todays Task - Self' :
                this.tabName === 'todaysTask' && this.visitRecord.typeOfUser === 'Other User' ? 'FV - Todays Task - Others' :
                this.tabName === 'beatPlanner' && this.visitRecord.typeOfUser === 'Self' ? 'FV - Beat Planner - Self' :
                this.tabName === 'beatPlanner' && this.visitRecord.typeOfUser === 'Other User' ? 'FV - Beat Planner - Others' :
                (!this.tabName && this.visitRecord.typeOfUser === 'Self') ? 'SR - Self' :
                (!this.tabName && this.visitRecord.typeOfUser === 'Other User') ? 'SR - Others' : ''
        };

        try {
            if(this.visitRecord.typeOfUser === 'Other User'){
                const ownerResult = await getOwnerIdBasedOnTerritory({ visitRecord: this.visitRecord, selectedObject: this.selectedObject });
                if (ownerResult) {
                    this.visitRecord.OwnerId = ownerResult.Id;
                    this.visitRecord.OwnerName = ownerResult.FirstName + ' ' + ownerResult.LastName;
                    console.log('OwnerId based on territory:', this.visitRecord.OwnerId);
                }
            }
            
            const visitCount = await validateNoOfVisit({ visitDateTime: this.visitRecord.Visit_Date_Time__c, OwnerId: this.visitRecord?.OwnerId });
            console.log('visitCount ===> ' + visitCount);
            if (visitCount && visitCount >= 2) {
                this.showToast('Error: Change Visit Date!!', `Already 2 visits are created for ${this.visitRecord.OwnerName}`, 'error');
                return;
            }

            await createVisit({ visitRecord: this.visitRecord, sendForApproval: this.visitRecord.SubmitForApproval});
            this.showToast('Success', 'Visit Record created successfully!!!', 'success');
            this.selectedObject = '';
            this.goBackToObjectSelection();
            if (this.moveToPreviousPage) {
                window.location.href = `/lightning/n/Field_Visit?c__key=${this.tabName}`;
            }
            
        } catch (error) {
            console.error('Error during visit creation process:', error);
            this.showToast('Error', 'An error occurred during visit creation process!', 'error');
        }
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
}