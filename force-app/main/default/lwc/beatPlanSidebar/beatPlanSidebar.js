import { LightningElement } from 'lwc';
export default class BeatPlanSidebar extends LightningElement {

    weekData = [
        {
            id: 1,
            title: 'Week 1 (1 Aug - 5 Aug)',
            kpis: [
                { label: 'Site Visit', style: 'background-color: #0070d2; color: white;' },
                { label: '2 CP Visit', style: 'background-color: #4caf50; color: white;' }
            ]
        },
        {
            id: 2,
            title: 'Week 2 (6 Aug - 11 Aug)',
            kpis: [
                { label: '4 Site Visit', style: 'background-color: #0070d2; color: white;' },
                { label: '1 New Partner', style: 'background-color: #f44336; color: white;' }
            ]
        },
        // Add Week 3–5 similarly...
    ];

}