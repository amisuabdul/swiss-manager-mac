# Working with Excel

You can type your players in Excel, bring them into Swiss-Manager, and send any list back to Excel. The files are ordinary Excel files.

## Players from Excel into Swiss-Manager

Make a sheet with only the table: no title above it, no notes, no empty rows. The first row has the column names, written exactly like this:

| Name | Fed | Rating nat | Birth | Club |
| --- | --- | --- | --- | --- |
| Bello, Amina | NGR | 1650 | 1998 | Lagos Chess Club |
| Okafor, Chidi | NGR | 1540 | 2004 | Abuja Knights |

You don't need every column, and the order doesn't matter. In **Name**, write the last name first. Other names you can use are **Title**, **FIDE-No**, **Rating int** and **Sex**.

1. Save the sheet in the **Swiss-Manager** folder in your home folder, and close it in Excel.
2. In Swiss-Manager, create or open your tournament and save it.
3. Choose **Other > Data import/export...**
4. On the left, select **Player data**, then click **Start**.
5. Choose your Excel file.
6. Check the names in the player list before you pair.

::: warning Put all players in one sheet
A second import replaces the players from the first one.
:::

If Swiss-Manager doesn't offer Excel files, save the tournament, quit, open Swiss-Manager again and repeat step 3.

These steps come from [Swiss-Manager's own guide](https://swiss-manager.at/unload/swiss_manager_user_guide.pdf). Importing from Excel hasn't been tried on a Mac yet, so test it with a few names first.

## Lists from Swiss-Manager into Excel

1. Open a list, for example the pairings or the standings, from the **Lists** menu.
2. Click **Excel** at the bottom of the list.
3. Save it, then double-click the file in Finder.

Changes you make in Excel don't go back into the tournament. Correct mistakes in Swiss-Manager, then make the list again.

## No Excel on your Mac?

**Numbers**, Apple's free spreadsheet program, opens these files too. To bring players from Numbers into Swiss-Manager, first choose **File > Export To > Excel...** in Numbers.
